#!/usr/bin/env bash
# Port-forwards Headlamp to localhost, mints a login token, and prints the URL.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd kubectl

NAMESPACE="headlamp"
SERVICE="headlamp"
SERVICE_ACCOUNT="headlamp"
LOCAL_PORT="${LOCAL_PORT:-8081}"
REMOTE_PORT=80

info "Context: $(current_context)"
info "Minting a 1h login token for ServiceAccount ${SERVICE_ACCOUNT} (${NAMESPACE})..."
TOKEN="$(kubectl -n "$NAMESPACE" create token "$SERVICE_ACCOUNT" --duration=1h)"

echo
echo "Headlamp:      http://localhost:${LOCAL_PORT}"
echo "Login token:   ${TOKEN}"
echo "(paste the token into Headlamp's login screen)"
echo
info "Port-forwarding ${NAMESPACE}/svc/${SERVICE} ${LOCAL_PORT} -> ${REMOTE_PORT}. Ctrl+C to stop."

exec kubectl -n "$NAMESPACE" port-forward "svc/${SERVICE}" "${LOCAL_PORT}:${REMOTE_PORT}"
