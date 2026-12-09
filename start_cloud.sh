#!/bin/sh
set -e

# 24/7 Watchdog loop inside container for Godot Dedicated 10v10 Room Server (:8090)
(
  while true; do
    echo "[RENDER] Starting Godot Dedicated 10v10 Room Server on :${IRON_CRYPT_WS_PORT:-8090}..."
    /usr/local/bin/godot --headless --path /app --script res://scripts/net/dedicated_room_server.gd || true
    echo "[RENDER] Godot room server exited — restarting in 2s..."
    sleep 2
  done
) &

# Start RAM-cached Web Server + /ws Reverse Proxy immediately on $PORT (passes Render healthcheck fast!)
echo "[RENDER] Starting IRON CRYPT Web + /ws Proxy on :${PORT:-10000}..."
exec python3 -u /app/tools/web_online_server.py
