#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

REBUILD=false
WITH_ICP=false
for arg in "$@"; do
  case "$arg" in
    --rebuild) REBUILD=true ;;
    --with-icp) WITH_ICP=true ;;
  esac
done

if [[ ! -f "$DIR/.env" ]]; then
  if [[ -f "$HOME/.config/opencode/opencode.json" ]]; then
    bash "$DIR/scripts/sync-env.sh"
  else
    cp "$DIR/.env.example" "$DIR/.env"
    echo "[WARN] Created .env from .env.example — set MODEL_API_KEY to enable live LLM chat."
  fi
fi

PROFILE_ARGS=()
if [[ "$WITH_ICP" == "true" ]]; then
  PROFILE_ARGS=(--profile icp)
fi

if [[ "$REBUILD" == "true" ]]; then
  echo "[BUILD] Rebuilding and starting Choreo Labs Integrator 5.1 demo stack..."
  docker compose "${PROFILE_ARGS[@]}" up -d --build --wait
else
  echo "[START] Starting Choreo Labs Integrator 5.1 demo stack..."
  docker compose "${PROFILE_ARGS[@]}" up -d --wait
fi

echo ""
echo "[OK] Choreo Labs Integrator 5.1 Enterprise Showcase is LIVE"
echo "     Interactive Showcase UI : http://localhost:9090"
echo "     ESB Gateway Health      : http://localhost:8290/esb/v1/health"
echo "     ESB XML-to-JSON Bridge  : http://localhost:8290/esb/xml/purchase-order"
echo "     MCP Server (7 tools)    : http://localhost:9091/mcp"
echo "     Core Backend Swagger    : http://localhost:8080/docs"
echo "     PostgreSQL (3,530+)     : postgresql://choreo@localhost:5439/enterprise_core"
if [[ "$WITH_ICP" == "true" ]]; then
  echo "     Control Plane (ICP)     : https://localhost:9743"
fi
