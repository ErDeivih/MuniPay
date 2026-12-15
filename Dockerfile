# syntax=docker/dockerfile:1

FROM node:24-bookworm-slim AS web-builder
ARG FLUTTER_VERSION=3.35.7
RUN apt-get update && apt-get install -y --no-install-recommends \
      git curl unzip xz-utils zip ca-certificates libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch ${FLUTTER_VERSION} https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}"
RUN flutter --version
WORKDIR /src
COPY pubspec.yaml pubspec.lock analysis_options.yaml ./
RUN flutter pub get
COPY lib ./lib
COPY web ./web
COPY assets ./assets
RUN flutter build web --release --no-pub

FROM node:24-bookworm-slim AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    PORT=8080 \
    DATABASE_PATH=/data/munipay.db \
    DATA_DIR=/data \
    WEB_DIR=/app/build/web
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund
COPY server ./server
COPY scripts/capturas.mjs ./scripts/capturas.mjs
COPY --from=web-builder /src/build/web ./build/web
RUN mkdir -p /data && chown -R node:node /app /data
USER node
EXPOSE 8080
VOLUME ["/data"]
CMD ["node", "server/src/server.js"]
