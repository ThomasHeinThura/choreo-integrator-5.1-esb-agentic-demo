#!/usr/bin/env bash
set -euo pipefail

TOML="/home/wso2carbon/wso2mi-4.7.0/conf/deployment.toml"
BASE_TOML="/home/wso2carbon/wso2mi-4.7.0/conf/deployment.base.toml"

if [[ ! -f "$BASE_TOML" ]]; then
  cp "$TOML" "$BASE_TOML"
fi
cp "$BASE_TOML" "$TOML"

if [[ -n "${ICP_SECRET:-}" ]]; then
  cat >> "$TOML" <<EOF

[icp_config]
enabled = true
environment = "${ICP_ENV:-dev}"
project = "${ICP_PROJECT:-enterprise-showcase}"
integration = "${ICP_INTEGRATION:-esb-gateway}"
runtime = "${ICP_RUNTIME:-esb-gateway-01}"
secret = "${ICP_SECRET}"
icp_url = "${ICP_SERVER_URL:-https://control-plane:9445}"
ssl_verify = false
management_url = "${ICP_MI_MANAGEMENT_URL:-https://esb-gateway:9164}"
EOF
fi

exec /home/wso2carbon/docker-entrypoint.sh "$@"
