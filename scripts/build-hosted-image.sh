#!/usr/bin/env bash
# Build + push the hosted-agent image (adapter + OpenCode harness) to the hosted stack's ACR.
# Usage: scripts/build-hosted-image.sh [tag]   (default tag v1; use unique tags, never :latest)
set -euo pipefail
cd "$(dirname "$0")/.."

TAG="${1:-v1}"
# manual rebuild leaves tfstate empty: allow explicit registry name via env (ACR_NAME)
ACR="${ACR_NAME:-}"
if [ -z "$ACR" ]; then
  ACR="$(terraform -chdir=terraform-hosted output -raw container_registry_name 2>/dev/null || true)"
fi
if [ -z "$ACR" ]; then
  echo "error: no ACR name (tfstate empty after manual rebuild?) — set ACR_NAME=<registry name> or import state first" >&2
  exit 1
fi

# Entra-token image pull by the project MI requires this policy (idempotent; azurerm 4.81 has no argument for it)
az acr config authentication-as-arm update -r "$ACR" --status enabled --only-show-errors

az acr build -r "$ACR" -t "log-agent-hosted:$TAG" --platform linux/amd64 hosted/

echo "image: $ACR.azurecr.io/log-agent-hosted:$TAG"
