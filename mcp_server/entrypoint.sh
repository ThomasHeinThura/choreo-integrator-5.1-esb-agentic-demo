#!/usr/bin/env bash
set -euo pipefail

cat > /tmp/Config.toml <<EOF
esbBaseUrl = "${ESB_BASE_URL:-http://esb-gateway:8290/esb/v1}"
EOF

export BAL_CONFIG_FILES="/tmp/Config.toml"
exec java -jar /app/mcp_server.jar
