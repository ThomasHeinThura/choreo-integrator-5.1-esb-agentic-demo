FROM node:22-alpine AS builder

WORKDIR /web_app
COPY web_app/package.json web_app/package-lock.json* ./
RUN npm ci || npm install
COPY web_app/ ./
COPY web/assets /web/assets
RUN npm run build

FROM nginx:1.27-alpine

RUN apk add --no-cache curl \
    && rm -f /etc/nginx/conf.d/default.conf

COPY web_app/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /web /usr/share/nginx/html

EXPOSE 3000

HEALTHCHECK --interval=10s --timeout=5s --start-period=5s --retries=6 \
    CMD curl -sf http://localhost:3000/ >/dev/null || exit 1
