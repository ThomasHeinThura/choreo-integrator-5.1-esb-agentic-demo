#!/usr/bin/env bash
set -euo pipefail

TOML="/home/wso2carbon/wso2mi-4.7.0/conf/deployment.toml"
BASE_TOML="/home/wso2carbon/wso2mi-4.7.0/conf/deployment.base.toml"
LOG4J="/home/wso2carbon/wso2mi-4.7.0/conf/log4j2.properties"
BASE_LOG4J="/home/wso2carbon/wso2mi-4.7.0/conf/log4j2.base.properties"

if [[ ! -f "$BASE_TOML" ]]; then
  cp "$TOML" "$BASE_TOML"
fi
cp "$BASE_TOML" "$TOML"

if [[ ! -f "$BASE_LOG4J" ]]; then
  cp "$LOG4J" "$BASE_LOG4J"
fi
cp "$BASE_LOG4J" "$LOG4J"

# Format MI carbon log lines with ISO-8601 timestamp + [icp.runtimeId=...] suffix for ICP/OpenSearch
sed -i 's|^appender\.CARBON_LOGFILE\.layout\.pattern = .*|appender.CARBON_LOGFILE.layout.pattern = [%d{yyyy-MM-dd'\''T'\''HH:mm:ss.SSSXXX}] %5p {%c} - %m %ex ${sys:icp.runtime.log.suffix:-}%n|' "$LOG4J"

# Enable Synapse per-request analytics metrics logging (SYNAPSE_ANALYTICS_DATA -> wso2carbon.log)
cat >> "$TOML" <<EOF

[mediation]
flow.statistics.enable = true
flow.statistics.capture_all = true

[analytics]
enabled = true
prefix = "SYNAPSE_ANALYTICS_DATA"
api_analytics.enabled = true
proxy_service_analytics.enabled = true
sequence_analytics.enabled = true
endpoint_analytics.enabled = true
inbound_endpoint_analytics.enabled = true
data_service_analytics.enabled = true
EOF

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
