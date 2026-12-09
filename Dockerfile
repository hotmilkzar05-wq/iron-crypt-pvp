# IRON CRYPT — Render.com Singapore (Free Tier, ~35ms ping from Thailand, ZERO credit card!)
# Runs BOTH Dedicated 10v10 Room Server (:8090) with Auto-Restart Watchdog + RAM-Cached Web/WS Proxy ($PORT)
FROM ubuntu:24.04

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl unzip gzip python3 libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*

# Install Godot 4.7.2-stable Linux x86_64 Headless
RUN curl -fsSL -o /tmp/godot.zip \
      https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip \
    && unzip -q /tmp/godot.zip -d /usr/local/bin \
    && mv /usr/local/bin/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot \
    && rm -f /tmp/godot.zip

WORKDIR /app
COPY project.godot /app/
COPY scripts /app/scripts
COPY assets/fonts /app/assets/fonts
COPY build_web /app/build_web
COPY tools/web_online_server.py /app/tools/web_online_server.py
COPY start_cloud.sh /app/start_cloud.sh

# Restore uncompressed fallbacks alongside .gz so ETag/gzip & non-gzip clients both work 100%
RUN for f in index.wasm index.pck index.js; do \
      if [ -f "/app/build_web/${f}.gz" ] && [ ! -f "/app/build_web/${f}" ]; then \
        gzip -dk "/app/build_web/${f}.gz"; \
      fi; \
    done \
    && sed -i 's/\r$//' /app/start_cloud.sh \
    && chmod +x /app/start_cloud.sh

ENV PORT=10000
ENV IRON_CRYPT_WS_PORT=8090
EXPOSE 10000

CMD ["/app/start_cloud.sh"]
