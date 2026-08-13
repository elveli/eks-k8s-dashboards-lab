#!/usr/bin/env bash
# Shared helpers, sourced by the other scripts in this directory.

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==>\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31m==>\033[0m %s\n' "$*" >&2; }

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    err "'$1' is required but not found on PATH."
    exit 1
  fi
}

current_context() {
  kubectl config current-context 2>/dev/null || true
}
