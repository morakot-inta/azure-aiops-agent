"""Responses adapter for the hosted agent: one headless OpenCode turn per request.

Pattern per Foundry blog "Foundry hosted agents: run coding harnesses like OpenCode and Pi"
(2026-12-08): azure-ai-agentserver-responses serves Responses on :8088; the handler fetches a
fresh Entra token (agent identity) per turn and passes it to the harness process env only.
OpenCode session id is kept in $HOME so the next turn of the same platform session continues
the same conversation; $HOME survives sandbox stop/resume.

OpenCode `run --format json` event shapes (packages/opencode/src/cli/cmd/run.ts, v1.19.6):
  {"type":"text","sessionID":...,"part":{"type":"text","text":...,"time":{"end":...}}}
  {"type":"tool_use","sessionID":...,"part":{"tool":...,"state":{"status":...}}}
  {"type":"error","sessionID":...,"error":{"name":...,"data":{"message":...}}}
`run` boots an in-process server per invocation, so per-turn env (the fresh token) is honoured.
"""

import asyncio
import json
import os
import pathlib
import sys

from azure.ai.agentserver.responses import ResponsesAgentServerHost, ResponsesServerOptions, TextResponse
from azure.identity import DefaultAzureCredential

HOME = pathlib.Path(os.environ.get("HOME", "/home/session"))
SESSION_MAP = HOME / ".log-agent-opencode-sessions.json"
MODEL = os.environ.get("OPENCODE_MODEL", "foundry/gpt-4.1")
TURN_TIMEOUT = float(os.environ.get("HARNESS_TIMEOUT_SECONDS", "300"))

credential = DefaultAzureCredential()
# steerable_conversations=True is REQUIRED for multi-turn memory: with the default (False)
# conversation_chain_id is each turn's own response_id (one-shot case), so the session map
# never hits. With it enabled, chained turns (client sends previous_response_id) share one
# rchain_<partition> id — stable across turns and crash recovery (adapter _chain_id.py).
app = ResponsesAgentServerHost(options=ResponsesServerOptions(steerable_conversations=True))


def log(msg: str) -> None:
    print(msg, file=sys.stderr, flush=True)


def load_map() -> dict:
    try:
        return json.loads(SESSION_MAP.read_text())
    except (OSError, ValueError):
        return {}


def save_map(mapping: dict) -> None:
    SESSION_MAP.write_text(json.dumps(mapping))


async def run_harness(prompt: str, token: str, session_id: str | None) -> tuple[str, str | None, list[str]]:
    cmd = ["opencode", "run", "--format", "json", "--model", MODEL]
    if session_id:
        cmd += ["--session", session_id]
    cmd.append(prompt)
    env = {**os.environ, "FOUNDRY_TOKEN": token}
    proc = await asyncio.create_subprocess_exec(
        *cmd, cwd=str(HOME), env=env,
        stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE,
    )
    try:
        out, err = await asyncio.wait_for(proc.communicate(), timeout=TURN_TIMEOUT)
    except asyncio.TimeoutError:
        proc.kill()
        raise RuntimeError(f"harness turn exceeded {TURN_TIMEOUT:.0f}s")
    if err:
        log("[harness stderr] " + err.decode(errors="replace")[-2000:])

    events = []
    for line in out.decode(errors="replace").splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            events.append(json.loads(line))
        except ValueError:
            log("[harness non-json] " + line[:300])

    sid = next((e.get("sessionID") for e in events if e.get("sessionID")), None)
    texts = [e["part"]["text"] for e in events if e.get("type") == "text" and e.get("part", {}).get("text")]
    tools = [
        "%s (%s)" % (e["part"].get("tool"), e["part"].get("state", {}).get("status"))
        for e in events if e.get("type") == "tool_use"
    ]
    errors = [
        str(e.get("error", {}).get("data", {}).get("message") or e.get("error", {}).get("name"))
        for e in events if e.get("type") == "error"
    ]
    answer = "\n".join(t.strip() for t in texts if t.strip())
    if not answer:
        answer = "harness produced no answer" + (": " + "; ".join(errors) if errors else "")
    elif errors:
        log("[harness errors] " + "; ".join(errors))
    return answer, sid, tools


@app.response_handler
async def handler(request, context, _cancel):
    prompt = await context.get_input_text() or "Say hello."
    # fresh token per turn, handed to this turn's harness process only (never stored in config)
    token = credential.get_token("https://cognitiveservices.azure.com/.default").token
    key = context.conversation_chain_id or "default"
    mapping = load_map()
    log(f"[turn] chain={key[:32]}… opencode_session={mapping.get(key)}")
    answer, sid, tools = await run_harness(prompt, token, mapping.get(key))
    if sid:
        mapping[key] = sid
        save_map(mapping)
    for t in tools:
        log("[tool] " + t)
    return TextResponse(context, request, text=answer)


app.run()
