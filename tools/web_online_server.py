#!/usr/bin/env python3
r"""
IRON CRYPT — Fast-Load Single-Port HTML5 Web Server + Transparent WebSocket (/ws) Reverse Proxy
- Serves `C:\IRON_CRYPT\build_web\` over HTTP on 0.0.0.0:8080 with:
  * Pre-compressed `.gz` support (`index.wasm.gz` ~10 MB vs 37.7 MB, `index.pck.gz` ~24 MB vs 44 MB -> 2.5x faster first load!)
  * Strong `ETag` + `If-None-Match` -> `304 Not Modified` (`0 KB` re-download for unchanged `index.wasm` / `index.pck` on refresh!)
  * `Cache-Control: no-cache` (always revalidates on F5 so new rebuilds appear immediately, while keeping unchanged files cached!)
- Transparently proxies WebSocket upgrades at `/ws` -> `127.0.0.1:8090` (Godot Headless DedicatedRoomServer)!
"""

import asyncio
import mimetypes
import os
import socket
import sys
import urllib.parse

WEB_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "build_web"))
LISTEN_HOST = "0.0.0.0"
LISTEN_PORT = int(os.environ.get("IRON_CRYPT_HTTP_PORT", os.environ.get("PORT", "8080")))
WS_BACKEND_HOST = "127.0.0.1"
WS_BACKEND_PORT = int(os.environ.get("IRON_CRYPT_WS_PORT", "8090"))

# RAM Cache for compressed static assets (serves 50+ simultaneous playtesters from pure RAM with 0 disk I/O!)
_FILE_RAM_CACHE: dict[str, tuple[float, int, bytes]] = {}

MIME_OVERRIDES = {
    ".html": "text/html; charset=utf-8",
    ".js": "application/javascript; charset=utf-8",
    ".mjs": "application/javascript; charset=utf-8",
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".svg": "image/svg+xml",
    ".ico": "image/x-icon",
    ".css": "text/css; charset=utf-8",
    ".json": "application/json; charset=utf-8",
}


async def pipe_stream(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while True:
            chunk = await reader.read(65536)
            if not chunk:
                break
            writer.write(chunk)
            await writer.drain()
    except Exception:
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


async def handle_ws_proxy(
    raw_head: bytes,
    client_reader: asyncio.StreamReader,
    client_writer: asyncio.StreamWriter,
) -> None:
    be_reader = None
    be_writer = None
    last_err = None
    # Cold-start grace (up to 4s) while Godot headless binds :8090 inside Cloud Run container
    for _ in range(10):
        try:
            be_reader, be_writer = await asyncio.open_connection(WS_BACKEND_HOST, WS_BACKEND_PORT)
            break
        except Exception as e:
            last_err = e
            await asyncio.sleep(0.4)
    if be_reader is None or be_writer is None:
        body = f"WebSocket room server offline ({last_err})".encode("utf-8")
        client_writer.write(
            b"HTTP/1.1 502 Bad Gateway\r\n"
            b"Content-Type: text/plain\r\n"
            + f"Content-Length: {len(body)}\r\nConnection: close\r\n\r\n".encode("ascii")
            + body
        )
        await client_writer.drain()
        client_writer.close()
        return

    # Disable Nagle buffering on both WebSocket ends for instant low-latency PvP packets!
    for wr in (client_writer, be_writer):
        sock = wr.get_extra_info("socket")
        if sock is not None:
            try:
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except Exception:
                pass

    be_writer.write(raw_head)
    await be_writer.drain()
    await asyncio.gather(
        pipe_stream(client_reader, be_writer),
        pipe_stream(be_reader, client_writer),
        return_exceptions=True,
    )


async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        raw_head = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), timeout=15.0)
    except Exception:
        writer.close()
        return

    try:
        head_text = raw_head.decode("latin-1")
        lines = head_text.split("\r\n")
        if not lines:
            writer.close()
            return
        parts = lines[0].split(" ")
        if len(parts) < 2:
            writer.close()
            return
        method = parts[0].upper()
        raw_target = parts[1]
        parsed = urllib.parse.urlsplit(raw_target)
        url_path = urllib.parse.unquote(parsed.path)

        headers = {}
        for ln in lines[1:]:
            if ":" in ln:
                k, v = ln.split(":", 1)
                headers[k.strip().lower()] = v.strip()

        # 1. Transparent WebSocket reverse proxy at `/ws` -> Godot DedicatedRoomServer (127.0.0.1:8090)
        if headers.get("upgrade", "").lower() == "websocket" or url_path == "/ws":
            await handle_ws_proxy(raw_head, reader, writer)
            return

        # 2. Health endpoint
        if url_path == "/health":
            body = b'{"ok":true,"game":"IRON CRYPT"}'
            resp = (
                "HTTP/1.1 200 OK\r\n"
                "Content-Type: application/json\r\n"
                f"Content-Length: {len(body)}\r\n"
                "Cache-Control: no-cache\r\n"
                "Connection: close\r\n\r\n"
            ).encode("ascii") + body
            writer.write(resp)
            await writer.drain()
            writer.close()
            return

        if method not in ("GET", "HEAD"):
            writer.write(b"HTTP/1.1 405 Method Not Allowed\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
            await writer.drain()
            writer.close()
            return

        # 3. Static HTML5 build serving with Pre-Compressed GZIP + Strong ETag / 304 Not Modified!
        rel = url_path.lstrip("/")
        if not rel or rel.endswith("/"):
            rel = os.path.join(rel, "index.html")
        target = os.path.abspath(os.path.join(WEB_ROOT, rel))
        if not target.startswith(WEB_ROOT) or not os.path.isfile(target):
            body = b"404 Not Found - Run Rebuild_Web.bat first!"
            resp = (
                "HTTP/1.1 404 Not Found\r\n"
                "Content-Type: text/plain; charset=utf-8\r\n"
                f"Content-Length: {len(body)}\r\n"
                "Connection: close\r\n\r\n"
            ).encode("ascii") + body
            writer.write(resp)
            await writer.drain()
            writer.close()
            return

        ext = os.path.splitext(target)[1].lower()
        ctype = MIME_OVERRIDES.get(ext) or mimetypes.guess_type(target)[0] or "application/octet-stream"

        accept_enc = headers.get("accept-encoding", "").lower()
        gz_path = target + ".gz"
        use_gz = ("gzip" in accept_enc) and os.path.isfile(gz_path) and (os.path.getmtime(gz_path) >= os.path.getmtime(target))
        serve_path = gz_path if use_gz else target

        st = os.stat(serve_path)
        etag = f'"{st.st_size}-{int(st.st_mtime)}{"-gz" if use_gz else ""}"'
        inm = headers.get("if-none-match", "").strip()
        if inm == etag:
            resp_304 = (
                "HTTP/1.1 304 Not Modified\r\n"
                f"ETag: {etag}\r\n"
                "Cache-Control: no-cache\r\n"
                "Vary: Accept-Encoding\r\n"
                "Cross-Origin-Opener-Policy: same-origin\r\n"
                "Cross-Origin-Embedder-Policy: credentialless\r\n"
                "Cross-Origin-Resource-Policy: cross-origin\r\n"
                "Connection: close\r\n\r\n"
            )
            writer.write(resp_304.encode("ascii"))
            await writer.drain()
            writer.close()
            return

        enc_hdr = "Content-Encoding: gzip\r\n" if use_gz else ""
        header_str = (
            "HTTP/1.1 200 OK\r\n"
            f"Content-Type: {ctype}\r\n"
            f"{enc_hdr}"
            f"Content-Length: {st.st_size}\r\n"
            f"ETag: {etag}\r\n"
            "Cache-Control: no-cache\r\n"
            "Vary: Accept-Encoding\r\n"
            "Cross-Origin-Opener-Policy: same-origin\r\n"
            "Cross-Origin-Embedder-Policy: credentialless\r\n"
            "Cross-Origin-Resource-Policy: cross-origin\r\n"
            "Connection: close\r\n\r\n"
        )
        writer.write(header_str.encode("ascii"))
        await writer.drain()

        if method == "GET":
            cached = _FILE_RAM_CACHE.get(serve_path)
            if cached is not None and cached[0] == st.st_mtime and cached[1] == st.st_size:
                data = cached[2]
            else:
                with open(serve_path, "rb") as f:
                    data = f.read()
                if st.st_size <= 24 * 1024 * 1024:
                    _FILE_RAM_CACHE[serve_path] = (st.st_mtime, st.st_size, data)
            view = memoryview(data)
            for off in range(0, len(view), 131072):
                writer.write(view[off:off + 131072])
                await writer.drain()
    except Exception:
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


async def main() -> None:
    server = await asyncio.start_server(handle_client, LISTEN_HOST, LISTEN_PORT)
    print(f"[IRON CRYPT Fast Web+WS Proxy] Serving {WEB_ROOT} (GZIP + ETag/304 ON!)")
    print(f"[IRON CRYPT Fast Web+WS Proxy] Listening on http://{LISTEN_HOST}:{LISTEN_PORT}  (/ws -> {WS_BACKEND_HOST}:{WS_BACKEND_PORT})")
    sys.stdout.flush()
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
