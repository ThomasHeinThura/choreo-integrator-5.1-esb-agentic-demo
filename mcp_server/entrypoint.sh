#!/usr/bin/env bash
set -euo pipefail

LOG_DIR="${BI_LOG_DIR:-/var/log/bi/mcp-server}"
mkdir -p "$LOG_DIR" 2>/dev/null || true

cat > /tmp/Config.toml <<EOF
esbBaseUrl = "${ESB_BASE_URL:-http://esb-gateway:8290/esb/v1}"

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
integration = "${ICP_INTEGRATION:-mcp-server}"
runtime = "${ICP_RUNTIME:-mcp-server-01}"
secret = "${ICP_SECRET:-pending-icp-connect-placeholder-32b}"
serverUrl = "${ICP_SERVER_URL:-https://control-plane:9445}"
runtimeHostUrl = "http://mcp-server:9091"
runtimeIdFile = "/tmp/.icp_runtime_id"
enableWorkflowManagement = false
EOF

export BAL_CONFIG_FILES="/tmp/Config.toml"
exec java --enable-native-access=ALL-UNNAMED -XX:+ExitOnOutOfMemoryError -jar /app/mcp_server.jar
