#!/usr/bin/env python3
"""Ask the log-agent a question via the OpenAI-compatible Responses API.

Usage:
  python3 agent/ask.py "Which errors happened in the last hour? Summarise them."
  python3 agent/ask.py --conversation <conv_id> "When did timeouts peak?"
"""

import argparse
import subprocess
import sys
from pathlib import Path

from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

ROOT = Path(__file__).resolve().parent.parent
AGENT_NAME = "log-agent"


def tf_output(name: str) -> str:
    return subprocess.run(
        ["terraform", "-chdir=terraform", "output", "-raw", name],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.strip()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("question")
    parser.add_argument("--conversation", help="reuse an existing conversation id for follow-ups")
    args = parser.parse_args()

    endpoint = tf_output("foundry_project_endpoint")

    with DefaultAzureCredential() as credential, AIProjectClient(
        endpoint=endpoint, credential=credential
    ) as project:
        openai = project.get_openai_client(agent_name=AGENT_NAME)
        conversation_id = args.conversation
        if not conversation_id:
            conversation = openai.conversations.create()
            conversation_id = conversation.id
            print(f"[conversation: {conversation_id}]", file=sys.stderr)

        response = openai.responses.create(conversation=conversation_id, input=args.question)

        # Show the tool traffic so the answer is auditable (KQL used + raw results).
        for item in response.output:
            if item.type == "mcp_call":
                print(f"\n--- tool call: {item.name} ---", file=sys.stderr)
                print(f"arguments: {item.arguments}", file=sys.stderr)
                output = item.output or ""
                print(f"output: {output[:2000]}{'…' if len(output) > 2000 else ''}", file=sys.stderr)
            elif item.type == "mcp_list_tools":
                names = [t.name for t in (item.tools or [])]
                print(f"[mcp tools discovered: {names}]", file=sys.stderr)

        print(response.output_text)


if __name__ == "__main__":
    main()
