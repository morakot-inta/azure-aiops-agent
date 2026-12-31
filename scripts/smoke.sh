#!/usr/bin/env bash
# End-to-end smoke test for the PoC (run after apply + deploy-function + agent):
#   ./scripts/smoke.sh            # seeds fresh logs, waits WAIT seconds (default 150)
#   WAIT=0 ./scripts/smoke.sh     # skip the wait when logs are already ingested
# Checks, in order: MCP auth, tool discovery, guardrail clamping, management-command
# rejection, seeding, then two real agent turns (answer + follow-up in same conversation).
set -uo pipefail
cd "$(dirname "$0")/.."
WAIT="${WAIT:-150}"

RG="$(terraform -chdir=terraform output -raw resource_group_name)"
APP="$(terraform -chdir=terraform output -raw function_app_name)"
DEMO="$(terraform -chdir=terraform output -raw function_app_demo_name)"
MCP_URL="$(terraform -chdir=terraform output -raw mcp_server_url)"
DEMO_URL="$(terraform -chdir=terraform output -raw demo_logs_url)"
MCP_KEY="$(az functionapp keys list -g "$RG" -n "$APP" --query systemKeys.mcp_extension -o tsv)"
DEMO_KEY="$(az functionapp keys list -g "$RG" -n "$DEMO" --query functionKeys.default -o tsv)"

pass=0; fail=0
check() { # check <name> <ok:0|1>
  if [ "$2" -eq 0 ]; then pass=$((pass + 1)); echo "PASS  $1";
  else fail=$((fail + 1)); echo "FAIL  $1"; fi
}
mcp() { # mcp <json-rpc body> -> response body on stdout
  curl -s -X POST "$MCP_URL" -H "x-functions-key: $MCP_KEY" \
    -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" -d "$1"
}

# 1. webhook without a key must be 401
code=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$MCP_URL" \
  -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}')
check "MCP webhook rejects missing key (401, got $code)" "$([ "$code" = 401 ]; echo $?)"

# 2. tool discovery with the system key
body=$(mcp '{"jsonrpc":"2.0","id":1,"method":"tools/list"}')
check "tools/list exposes query_logs + list_tables" \
  "$(echo "$body" | grep -q query_logs && echo "$body" | grep -q list_tables; echo $?)"

# 3. guardrails clamp hours/limit in code, not in the prompt
body=$(mcp '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"query_logs","arguments":{"kql":"AppTraces | project TimeGenerated, Message","hours":999,"limit":99999}}}')
check "hours clamped to 24" "$(echo "$body" | grep -qE 'timespanHours(\\u0022|\\"):24'; echo $?)"
check "limit clamped to 500 (| take 500 appended)" "$(echo "$body" | grep -qF '| take 500'; echo $?)"

# 4. management commands rejected
body=$(mcp '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"query_logs","arguments":{"kql":".show tables"}}}')
check "management command rejected" "$(echo "$body" | grep -qF 'management commands are not allowed'; echo $?)"

# 5. seed fresh demo logs
for i in 1 2; do
  out=$(curl -s -X POST "$DEMO_URL" -H "x-functions-key: $DEMO_KEY")
  echo "$out" | grep -q '"emitted":5' || { check "seeder emits logs" 1; break; }
  [ "$i" = 2 ] && check "seeder emits logs" 0
done

# 6. wait for App Insights -> LAW ingestion, then ask the agent
if [ "$WAIT" -gt 0 ]; then echo "…waiting ${WAIT}s for ingestion"; sleep "$WAIT"; fi
ans=$(mktemp); traf=$(mktemp)
.venv/bin/python agent/ask.py "Which errors happened in the last hour? Summarise them." >"$ans" 2>"$traf"
check "agent answers with the seeded error types" "$(grep -qE 'OrderTimeout|PaymentDeclined' "$ans"; echo $?)"
check "agent used the MCP tool (auditable traffic)" "$(grep -q 'tool call: query_logs' "$traf"; echo $?)"
conv=$(grep -o 'conv_[A-Za-z0-9]*' "$traf" | head -1)

# 7. follow-up in the same conversation
.venv/bin/python agent/ask.py --conversation "$conv" "Do these two errors occur together? Compare them by orderId." >"$ans" 2>"$traf"
check "follow-up correlates orderIds" "$(grep -qE 'orderId' "$ans"; echo $?)"
rm -f "$ans" "$traf"

echo
echo "smoke: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
