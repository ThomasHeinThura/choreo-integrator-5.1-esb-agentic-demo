#!/usr/bin/env bash
set -euo pipefail

# All-in-One Launcher for Choreo Labs Integrator 5.1 Enterprise Showcase (7 Docker containers).
# Default mode pulls prebuilt multi-arch (amd64 + arm64) images from GHCR — zero local build needed.
# Pass --build (or --rebuild) to compile locally from source instead.

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

BUILD_LOCAL=false
SKIP_PULL=false
SKIP_ICP_CONNECT=false
for arg in "$@"; do
  case "$arg" in
    --build|--rebuild) BUILD_LOCAL=true ;;
    --no-pull) SKIP_PULL=true ;;
    --skip-icp) SKIP_ICP_CONNECT=true ;;
  esac
done

COMPOSE_ARGS=()
if [[ -z "${COMPOSE_FILE:-}" && ! -f "$DIR/docker-compose.yml" && -f "$DIR/docker-compose.ghcr.yml" ]]; then
  COMPOSE_ARGS=(-f "$DIR/docker-compose.ghcr.yml")
fi

if [[ ! -f "$DIR/.env" ]]; then
  if [[ -f "$HOME/.config/opencode/opencode.json" && -f "$DIR/scripts/sync-env.sh" ]]; then
    bash "$DIR/scripts/sync-env.sh"
  else
    cp "$DIR/.env.example" "$DIR/.env"
    echo "[WARN] Created .env from .env.example."
  fi
fi

# Check whether a real AI model key is configured (without printing the key)
MODEL_KEY_VAL="$(grep -E '^MODEL_API_KEY=' "$DIR/.env" 2>/dev/null | tail -n 1 | cut -d'=' -f2- | tr -d '"' | tr -d "'" || true)"
if [[ -z "$MODEL_KEY_VAL" || "$MODEL_KEY_VAL" == "replace-with-your-api-key" ]]; then
  echo ""
  echo "==========================================================================="
  echo " [IMPORTANT] AI MODEL API KEY NOT CONFIGURED IN .env"
  echo "---------------------------------------------------------------------------"
  echo " Live AI Agent chats (Payments, ERP, Lending, Customer 360) REQUIRE an"
  echo " AI model endpoint and key in .env:"
  echo "   MODEL_SERVICE_URL=https://<your-endpoint>/openai/v1"
  echo "   MODEL_API_KEY=<your-api-key>"
  echo "   MODEL_DEPLOYMENT_ID=<your-model-or-deployment-name>"
  echo ""
  echo " The stack will still boot cleanly (Web UI, ICP 2.1.0, ESB XML-to-JSON,"
  echo " 8 MCP tools, 5,600-row PostgreSQL, and 0-LLM Prompt Injection blocks),"
  echo " but live agent replies require MODEL_API_KEY + container restart."
  echo "==========================================================================="
  echo ""
fi

if [[ "$BUILD_LOCAL" == "true" ]]; then
  echo "[BUILD] Building from local source and starting all 9 showcase containers (incl. OpenSearch + Fluent Bit)..."
  docker compose ${COMPOSE_ARGS[@]+"${COMPOSE_ARGS[@]}"} up -d --build --wait
else
  if [[ "$SKIP_PULL" == "false" ]]; then
    echo "[PULL] Pulling prebuilt multi-arch images from GitHub Container Registry (GHCR)..."
    docker compose ${COMPOSE_ARGS[@]+"${COMPOSE_ARGS[@]}"} pull
  fi
  echo "[START] Starting all 9 Choreo Labs Integrator 5.1 containers (incl. OpenSearch + Fluent Bit)..."
  docker compose ${COMPOSE_ARGS[@]+"${COMPOSE_ARGS[@]}"} up -d --wait
fi

if [[ "$SKIP_ICP_CONNECT" == "false" && -f "$DIR/scripts/connect-icp.sh" ]]; then
  echo "[ICP] Connecting esb-gateway (MI), mcp-server (BI), and ai-agent (BI) to WSO2 ICP 2.1.0..."
  bash "$DIR/scripts/connect-icp.sh"
fi

echo ""
echo "[OK] Choreo Labs Integrator 5.1 Enterprise Showcase is LIVE (9 containers + OpenSearch connected)"
echo "     Showcase Web UI (Docker) : http://localhost:3000"
echo "     Direct AI Agent API / UI : http://localhost:9090"
echo "     WSO2 Control Plane (ICP) : https://localhost:9446  (admin / admin — live Metrics & Logs!)"
echo "     OpenSearch API           : http://localhost:9200/_cat/indices?v"
echo "     ESB Gateway Health       : http://localhost:8290/esb/v1/health"
echo "     ESB XML-to-JSON Bridge   : http://localhost:8290/esb/xml/purchase-order"
echo "     MCP Server (8 tools)     : http://localhost:9091/mcp"
echo "     Core Backend Swagger     : http://localhost:8080/docs"
echo "     PostgreSQL (5,600 rows)  : postgresql://choreo@localhost:5439/enterprise_core"
