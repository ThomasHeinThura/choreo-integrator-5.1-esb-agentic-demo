FROM node:22-alpine AS web-builder

WORKDIR /web_app
COPY web_app/package.json web_app/package-lock.json* ./
RUN npm ci || npm install
COPY web_app/ ./
COPY web/assets /web/assets
RUN npm run build

FROM ballerina/ballerina:2201.14.2 AS builder

USER root
WORKDIR /src

COPY ai_agent/Ballerina.toml ai_agent/Dependencies.toml* ./
COPY ai_agent/*.bal ./

RUN bal build --offline --locking-mode=soft || bal build --locking-mode=soft

FROM eclipse-temurin:25-jre

RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=builder /src/target/bin/ai_agent.jar /app/ai_agent.jar
COPY --from=web-builder /web /app/web
COPY ai_agent/entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

EXPOSE 9090

HEALTHCHECK --interval=10s --timeout=5s --start-period=25s --retries=6 \
    CMD curl -sf http://localhost:9090/api/status >/dev/null || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
