#!/usr/bin/env bash
# `make status` - one-shot live overview of the lab: context, nodes, pods in
# the lab's namespaces, and HPA state. Not a substitute for `make verify`
# (that's the static validate/tflint + readiness check); this is "what's
# running right now."
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd kubectl

LAB_NAMESPACES="headlamp skooner radar demo demo-broken demo-batch"

info "Context: $(current_context)"

if ! kubectl cluster-info >/dev/null 2>&1; then
  err "No reachable cluster in the current kubectl context."
  exit 1
fi

echo
info "Nodes:"
kubectl get nodes -o wide

for ns in $LAB_NAMESPACES; do
  echo
  if kubectl get namespace "$ns" >/dev/null 2>&1; then
    info "Pods in ${ns}:"
    kubectl -n "$ns" get pods -o wide
  else
    warn "Namespace ${ns} not found (not applied, or enable_chaos_workloads=false for demo-broken)."
  fi
done

echo
info "HPA:"
kubectl -n demo get hpa 2>/dev/null || warn "No HPA found in demo namespace."
