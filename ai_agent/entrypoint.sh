#!/usr/bin/env bash
set -euo pipefail

LOG_DIR="${BI_LOG_DIR:-/var/log/bi/ai-agent}"
mkdir -p "$LOG_DIR" 2>/dev/null || true

cat > /tmp/Config.toml <<EOF
modelProviderMode = "${MODEL_PROVIDER:-auto}"
modelServiceUrl = "${MODEL_SERVICE_URL:-https://placeholder.invalid/openai/v1}"
modelApiKey = "${MODEL_API_KEY:-}"
modelDeploymentId = "${MODEL_DEPLOYMENT_ID:-gpt-6-luna}"
mcpServerUrl = "${MCP_SERVER_URL:-http://mcp-server:9091/mcp}"
esbBaseUrl = "${ESB_BASE_URL:-http://esb-gateway:8290/esb/v1}"
esbXmlUrl = "${ESB_XML_URL:-http://esb-gateway:8290/esb/xml}"
backendBaseUrl = "${BACKEND_BASE_URL:-http://core-backend:8080}"
webDir = "/app/web"

[ballerina.observe]
metricsLogsEnabled = true

[ballerina.log]
level = "INFO"
format = "logfmt"

[[ballerina.log.destinations]]
type = "stderr"

[[ballerina.log.destinations]]
path = "${LOG_DIR}/app.log"

[ballerinax.metrics.logs]
logFilePath = "${LOG_DIR}/metrics.log"
logLevel = "INFO"
logFormat = "logfmt"

[wso2.icp.runtime.bridge]
environment = "${ICP_ENV:-dev}"
project = "${ICP_PROJECT:-enterprise-showcase}"
integration = "${ICP_INTEGRATION:-ai-agent}"
runtime = "${ICP_RUNTIME:-ai-agent-01}"
secret = "${ICP_SECRET:-pending-icp-connect-placeholder-32b}"
serverUrl = "${ICP_SERVER_URL:-https://control-plane:9445}"
runtimeHostUrl = "http://ai-agent:9090"
runtimeIdFile = "/tmp/.icp_runtime_id"
enableWorkflowManagement = false
EOF

export BAL_CONFIG_FILES="/tmp/Config.toml"
exec java --enable-native-access=ALL-UNNAMED -XX:+ExitOnOutOfMemoryError -jar /app/ai_agent.jar
