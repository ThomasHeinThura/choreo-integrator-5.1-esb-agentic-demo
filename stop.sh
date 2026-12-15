#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

docker compose --profile icp down --remove-orphans >/dev/null 2>&1 || docker compose down --remove-orphans >/dev/null 2>&1 || true
echo "[STOP] Choreo Labs Integrator 5.1 demo stack stopped."
