#!/usr/bin/env bash
# Single-turn call to log-agent through the raw OpenAI-compatible Responses endpoint.
# Proves the Phase 1 contract: any caller with an Entra token can invoke the agent,
# no SDK required. Prints the answer on stdout; tool calls + token usage on stderr.
#   ./scripts/ask-rest.sh "Which errors happened last night?"
set -euo pipefail
cd "$(dirname "$0")/.."
QUESTION="${1:?usage: ask-rest.sh \"question\"}"

ENDPOINT="$(terraform -chdir=terraform output -raw foundry_project_endpoint)"
TOKEN="$(az account get-access-token --resource https://ai.azure.com --query accessToken -o tsv)"

curl -sS -X POST "$ENDPOINT/agents/log-agent/endpoint/protocols/openai/responses?api-version=v1" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  --data "$(python3 -c 'import json,sys; print(json.dumps({"input": sys.argv[1]}))' "$QUESTION")" \
| .venv/bin/python -c '
import json, sys
r = json.load(sys.stdin)
if r.get("error"):
    sys.exit("error: " + json.dumps(r["error"], ensure_ascii=False))
for item in r.get("output", []):
    if item.get("type") == "mcp_call":
        print("[tool call: %s] %s" % (item.get("name"), item.get("arguments")), file=sys.stderr)
    elif item.get("type") == "message":
        for c in item.get("content", []):
            if c.get("type") == "output_text":
                print(c["text"])
u = r.get("usage", {})
print("[tokens in=%s out=%s | %s]" % (u.get("input_tokens"), u.get("output_tokens"), r.get("id")), file=sys.stderr)
'
