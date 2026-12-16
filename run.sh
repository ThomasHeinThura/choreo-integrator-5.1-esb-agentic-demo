#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

REBUILD=false
SKIP_ICP_CONNECT=false
for arg in "$@"; do
  case "$arg" in
    --rebuild) REBUILD=true ;;
    --skip-icp) SKIP_ICP_CONNECT=true ;;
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

if [[ "$REBUILD" == "true" ]]; then
  echo "[BUILD] Rebuilding and starting all 7 Choreo Labs Integrator 5.1 containers..."
  docker compose up -d --build --wait
else
  echo "[START] Starting all 7 Choreo Labs Integrator 5.1 containers..."
  docker compose up -d --wait
fi

if [[ "$SKIP_ICP_CONNECT" == "false" ]]; then
  echo "[ICP] Ensuring ESB Gateway, MCP Server, and AI Agent are registered in WSO2 ICP 2.1.0..."
  bash "$DIR/scripts/connect-icp.sh"
fi

echo ""
echo "[OK] Choreo Labs Integrator 5.1 Enterprise Showcase is LIVE (7 containers)"
echo "     Showcase Web UI (Docker) : http://localhost:3000"
echo "     Direct AI Agent API / UI : http://localhost:9090"
echo "     WSO2 Control Plane (ICP) : https://localhost:9446  (admin / admin)"
echo "     ESB Gateway Health       : http://localhost:8290/esb/v1/health"
echo "     ESB XML-to-JSON Bridge   : http://localhost:8290/esb/xml/purchase-order"
echo "     MCP Server (8 tools)     : http://localhost:9091/mcp"
echo "     Core Backend Swagger     : http://localhost:8080/docs"
echo "     PostgreSQL (5,600+ rows) : postgresql://choreo@localhost:5439/enterprise_core"
