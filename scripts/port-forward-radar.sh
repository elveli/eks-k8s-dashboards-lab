#!/usr/bin/env bash
# Port-forwards Radar (in-cluster deployment) to localhost. No token needed:
# this lab runs Radar with auth.mode=none, which is only safe because it's
# bound to localhost here via kubectl port-forward - never exposed via
# LoadBalancer/Ingress with auth.mode still "none".
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd kubectl

NAMESPACE="radar"
SERVICE="radar"
LOCAL_PORT="${LOCAL_PORT:-9280}"
REMOTE_PORT=9280

info "Context: $(current_context)"
echo
echo "Radar:         http://localhost:${LOCAL_PORT}"
echo "Auth:          none (port-forward is bound to localhost only)"
echo "MCP server:    on by default at http://localhost:${LOCAL_PORT}/mcp - see README for pointing Claude Code at it"
echo
info "Port-forwarding ${NAMESPACE}/svc/${SERVICE} ${LOCAL_PORT} -> ${REMOTE_PORT}. Ctrl+C to stop."

exec kubectl -n "$NAMESPACE" port-forward "svc/${SERVICE}" "${LOCAL_PORT}:${REMOTE_PORT}"
