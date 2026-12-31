#!/usr/bin/env bash
# Build + publish BOTH function apps (Flex Consumption: no remote build, node_modules ships).
#   function/      -> MCP tool server for the Foundry agent
#   function-demo/ -> solution-neutral demo log seeder
set -euo pipefail
ENV="${1:-poc}"
cd "$(dirname "$0")/.."

for pair in "function:function_app_name:APP_MCP" "function-demo:function_app_demo_name:APP_DEMO"; do
  dir="${pair%%:*}"
  rest="${pair#*:}"
  out="${rest%%:*}"
  var="${rest##*:}"
  # manual rebuild leaves tfstate empty: allow explicit names via env (APP_MCP / APP_DEMO)
  APP="${!var:-}"
  if [ -z "$APP" ]; then
    APP="$(terraform -chdir=terraform output -raw "$out" 2>/dev/null || true)"
  fi
  if [ -z "$APP" ]; then
    echo "error: no app name for $dir (tfstate empty after manual rebuild?) — set $var=<function app name> or import state first" >&2
    exit 1
  fi
  echo "publishing $dir -> $APP"
  (
    cd "$dir"
    rm -rf dist # tsc does not clean stale files
    npm install
    npm run build
    func azure functionapp publish "$APP" --javascript # TS is compiled to dist/; tell func it's JS
  )
done
