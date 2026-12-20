# Stage 1: Build ui/web static assets
FROM node:26-alpine AS web-builder
WORKDIR /app

RUN npm install -g pnpm
COPY pnpm-workspace.yaml pnpm-lock.yaml ./
COPY ui/web/package.json ./ui/web/package.json
RUN pnpm install --frozen-lockfile

COPY ui/web ./ui/web
RUN pnpm --filter web build

# Stage 2: Build server binary with embedded assets via Cargo
FROM rust:1.98-alpine AS server-builder
WORKDIR /app

RUN apk add --no-cache musl-dev
COPY server ./server
COPY --from=web-builder /app/ui/web/dist ./ui/web/dist

WORKDIR /app/server
RUN cargo build --release

# Stage 3: Minimal alpine runtime image
FROM alpine:3.24 AS runtime
RUN apk add --no-cache curl

COPY --from=server-builder /app/server/target/release/server /usr/local/bin/rigix-server

RUN printf '%s\n' \
  '#!/bin/sh' \
  'set -e' \
  'SESSION_FILE="/tmp/healthcheck-session-id"' \
  'if [ ! -f "$SESSION_FILE" ]; then' \
  '  cat /proc/sys/kernel/random/uuid > "$SESSION_FILE"' \
  'fi' \
  'exec curl -f -H "x-session-id: $(cat "$SESSION_FILE")" -H "x-client-platform: docker" -H "x-client-os: linux" -H "x-client-version: 0.1.0" http://localhost:8978/api/health' \
  > /usr/local/bin/healthcheck.sh && chmod +x /usr/local/bin/healthcheck.sh

RUN adduser -D -H rigix
USER rigix

ENV HOST=0.0.0.0
ENV PORT=8978
EXPOSE 8978

HEALTHCHECK --interval=5s --timeout=3s --start-period=5s --retries=10 \
  CMD ["/usr/local/bin/healthcheck.sh"]

CMD ["rigix-server"]
