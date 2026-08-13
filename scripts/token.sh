#!/usr/bin/env bash
# Mints a fresh login token for a dashboard, without touching port-forwarding.
# Useful when a port-forward from `make dash-*` is already running in another
# terminal and the previous token has expired.
#
# Usage: scripts/token.sh <headlamp|skooner|radar>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd kubectl

DASH="${1:-}"

case "$DASH" in
  headlamp)
    NAMESPACE="headlamp"
    SERVICE_ACCOUNT="headlamp"
    ;;
  skooner)
    NAMESPACE="skooner"
    SERVICE_ACCOUNT="skooner-sa"
    ;;
  radar)
    info "Radar runs with auth.mode=none in this lab - no token needed, just open the port-forwarded URL."
    exit 0
    ;;
  *)
    err "Usage: $0 <headlamp|skooner|radar>"
    exit 1
    ;;
esac

info "Context: $(current_context)"
TOKEN="$(kubectl -n "$NAMESPACE" create token "$SERVICE_ACCOUNT" --duration=1h)"
echo "$TOKEN"
