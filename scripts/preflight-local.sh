#!/usr/bin/env bash
# Preflight checks for the local (Docker Desktop) target. Run before
# `terraform apply` in envs/local so a misconfigured Docker Desktop fails
# fast with a fix hint, instead of halfway through an apply.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd docker
require_cmd kubectl

MIN_MEM_GB=6
MIN_CPUS=4

info "Checking Docker Desktop is running..."
if ! docker info >/dev/null 2>&1; then
  err "Docker Desktop does not appear to be running."
  err "Fix: start Docker Desktop and wait for it to report 'Running' in the menu bar, then re-run."
  exit 1
fi

info "Checking Kubernetes is enabled in Docker Desktop..."
if ! kubectl config get-contexts -o name 2>/dev/null | grep -qx "docker-desktop"; then
  err "No 'docker-desktop' kubeconfig context found."
  err "Fix: Docker Desktop > Settings > Kubernetes > check 'Enable Kubernetes', then Apply & Restart."
  exit 1
fi

info "Checking allocated CPU / memory..."
NCPU="$(docker info --format '{{.NCPU}}' 2>/dev/null || echo 0)"
MEM_BYTES="$(docker info --format '{{.MemTotal}}' 2>/dev/null || echo 0)"
MEM_GB=$(( MEM_BYTES / 1024 / 1024 / 1024 ))

if [ "$NCPU" -lt "$MIN_CPUS" ]; then
  err "Docker Desktop is allocated ${NCPU} CPUs; this lab wants at least ${MIN_CPUS}."
  err "Fix: Docker Desktop > Settings > Resources > raise CPU limit, then Apply & Restart."
  exit 1
fi

if [ "$MEM_GB" -lt "$MIN_MEM_GB" ]; then
  err "Docker Desktop is allocated ${MEM_GB} GB memory; this lab wants at least ${MIN_MEM_GB} GB."
  err "Fix: Docker Desktop > Settings > Resources > raise memory limit, then Apply & Restart."
  exit 1
fi

info "Switching kubectl context to docker-desktop..."
kubectl config use-context docker-desktop >/dev/null

info "Preflight OK: docker-desktop, ${NCPU} CPUs, ${MEM_GB} GB memory."
