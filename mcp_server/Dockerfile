FROM ballerina/ballerina:2201.14.2 AS builder

USER root
WORKDIR /src

COPY Ballerina.toml Dependencies.toml* ./
COPY *.bal ./

RUN bal build --offline || bal build

FROM eclipse-temurin:25-jre

RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=builder /src/target/bin/mcp_server.jar /app/mcp_server.jar
COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

EXPOSE 9091

HEALTHCHECK --interval=10s --timeout=5s --start-period=20s --retries=6 \
    CMD curl -sf -X POST http://localhost:9091/mcp \
      -H "Content-Type: application/json" \
      -H "Accept: application/json, text/event-stream" \
      -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"healthcheck","version":"2.0"}}}' >/dev/null || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
