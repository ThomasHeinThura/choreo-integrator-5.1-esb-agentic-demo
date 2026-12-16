FROM ballerina/ballerina:2201.14.2 AS builder

USER root
WORKDIR /src

COPY Ballerina.toml Dependencies.toml* ./
COPY *.bal ./

RUN bal build --offline || bal build

FROM ballerina/jvm-runtime:4.0

USER root
RUN apk add --no-cache bash curl \
    && addgroup -S troupe \
    && adduser -S -s /bin/bash -g 'ballerina' -G troupe -D ballerina

WORKDIR /app
COPY --from=builder /src/target/bin/mcp_server.jar /app/mcp_server.jar
COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh \
    && mkdir -p /var/log/bi/mcp-server \
    && chown -R ballerina:troupe /app /var/log/bi

USER ballerina

EXPOSE 9091 9264

HEALTHCHECK --interval=10s --timeout=5s --start-period=20s --retries=6 \
    CMD curl -sf -X POST http://localhost:9091/mcp \
      -H "Content-Type: application/json" \
      -H "Accept: application/json, text/event-stream" \
      -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"healthcheck","version":"2.0"}}}' >/dev/null || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
