#!/usr/bin/env bash
# Single-turn (or continued) call to log-agent-hosted through the raw Responses endpoint.
# Same contract as scripts/ask-rest.sh (PoC prompt agent) so the two solutions compare 1:1.
#   ./scripts/ask-hosted-rest.sh "Which errors happened last night?" [previous-response-id]
# Prints the answer on stdout; response id + session id on stderr. To continue the same
# conversation, pass the printed response id (caresp_…) back as $2: the payload field
# previous_response_id makes the platform route to the same sandbox and the adapter
# derive the same conversation_chain_id (the x-agent-session-id header is response-only,
# sending it on the request does nothing — see adapter _request_parsing._resolve_session_id).
set -euo pipefail
cd "$(dirname "$0")/.."
QUESTION="${1:?usage: ask-hosted-rest.sh \"question\" [previous-response-id]}"
PREV="${2:-}"

ENDPOINT="$(terraform -chdir=terraform-hosted output -raw foundry_project_endpoint)"
TOKEN="$(az account get-access-token --resource https://ai.azure.com --query accessToken -o tsv)"

curl -sS -D /tmp/ask-hosted-headers.$$ -X POST "$ENDPOINT/agents/log-agent-hosted/endpoint/protocols/openai/responses?api-version=v1" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  --data "$(python3 -c 'import json,sys; d={"input": sys.argv[1]};
if len(sys.argv)>2 and sys.argv[2]: d["previous_response_id"]=sys.argv[2]
print(json.dumps(d))' "$QUESTION" "$PREV")" \
| .venv/bin/python -c '
import json, sys
r = json.load(sys.stdin)
if r.get("error"):
    sys.exit("error: " + json.dumps(r["error"], ensure_ascii=False))
for item in r.get("output", []):
    if item.get("type") == "message":
        for c in item.get("content", []):
            if c.get("type") == "output_text":
                print(c["text"])
u = r.get("usage", {})
print("[tokens in=%s out=%s]" % (u.get("input_tokens"), u.get("output_tokens")), file=sys.stderr)
print("[response-id] %s" % r.get("id"), file=sys.stderr)
'
grep -i "^x-agent-session-id:" /tmp/ask-hosted-headers.$$ | tr -d '\r' | sed 's/^/[session] /' >&2 || true
rm -f /tmp/ask-hosted-headers.$$
