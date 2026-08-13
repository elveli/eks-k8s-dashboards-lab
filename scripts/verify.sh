#!/usr/bin/env bash
# `make verify` - static checks (terraform validate + tflint on both envs)
# plus, if a cluster is currently reachable, a readiness check on the three
# dashboards and the sample workloads.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

FAILED=0

check_env() {
  local env="$1"
  local dir="$ROOT_DIR/envs/$env"

  info "terraform validate (envs/${env})"
  if ! (cd "$dir" && terraform init -backend=false -input=false >/dev/null && terraform validate); then
    err "terraform validate failed for envs/${env}"
    FAILED=1
  fi

  if command -v tflint >/dev/null 2>&1; then
    info "tflint (envs/${env})"
    if ! (cd "$dir" && tflint --init >/dev/null 2>&1; tflint); then
      err "tflint failed for envs/${env}"
      FAILED=1
    fi
  else
    warn "tflint not installed - skipping lint for envs/${env} (see README for install instructions)"
  fi
}

check_env aws
check_env local

if command -v kubectl >/dev/null 2>&1 && kubectl cluster-info >/dev/null 2>&1; then
  info "Cluster reachable at context $(current_context) - checking dashboard/workload readiness..."

  check_deployment_ready() {
    local ns="$1" name="$2"
    if kubectl -n "$ns" get deployment "$name" >/dev/null 2>&1; then
      local ready
      ready="$(kubectl -n "$ns" get deployment "$name" -o jsonpath='{.status.readyReplicas}' 2>/dev/null)"
      if [ "${ready:-0}" -ge 1 ] 2>/dev/null; then
        info "  OK   ${ns}/${name} (${ready} ready)"
      else
        warn "  WAIT ${ns}/${name} (not ready yet)"
      fi
    else
      warn "  MISS ${ns}/${name} (not found - has this env been applied?)"
    fi
  }

  check_deployment_ready headlamp headlamp
  check_deployment_ready skooner  skooner
  check_deployment_ready radar    radar
  check_deployment_ready demo     frontend
  check_deployment_ready demo     backend

  if kubectl -n demo-broken get pod crashloop-demo >/dev/null 2>&1; then
    info "  OK   demo-broken/crashloop-demo present"
  else
    warn "  MISS demo-broken/crashloop-demo (enable_chaos_workloads may be false, or not applied)"
  fi
else
  warn "No reachable cluster in the current kubectl context - skipping dashboard readiness checks."
fi

if [ "$FAILED" -ne 0 ]; then
  err "verify: one or more checks failed"
  exit 1
fi

info "verify: all checks passed"
