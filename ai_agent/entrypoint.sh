#!/usr/bin/env bash
set -euo pipefail

cat > /tmp/Config.toml <<EOF
modelServiceUrl = "${MODEL_SERVICE_URL:-https://placeholder.invalid/openai/v1}"
modelApiKey = "${MODEL_API_KEY:-}"
modelDeploymentId = "${MODEL_DEPLOYMENT_ID:-gpt-6-luna}"
mcpServerUrl = "${MCP_SERVER_URL:-http://mcp-server:9091/mcp}"
esbBaseUrl = "${ESB_BASE_URL:-http://esb-gateway:8290/esb/v1}"
esbXmlUrl = "${ESB_XML_URL:-http://esb-gateway:8290/esb/xml}"
backendBaseUrl = "${BACKEND_BASE_URL:-http://core-backend:8080}"
webDir = "/app/web"
EOF

export BAL_CONFIG_FILES="/tmp/Config.toml"
exec java -jar /app/ai_agent.jar
