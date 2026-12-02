#!/usr/bin/env python3
"""Production-ready HTTP + WebSocket LAN server for DOMESTIQUE BASTON."""
import argparse
import base64
import gzip
import hashlib
import json
import mimetypes
import os
import random
import re
import socket
import struct
import subprocess
import threading
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB_DIR = os.path.join(ROOT, "web")

COMPRESSIBLE_EXTS = {".html", ".js", ".wasm", ".pck", ".css", ".json", ".svg"}
WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

mimetypes.add_type("application/wasm", ".wasm")
mimetypes.add_type("text/javascript", ".js")
mimetypes.add_type("application/octet-stream", ".pck")

GZIP_CACHE = {}
ETAG_CACHE = {}

ROOMS_LOCK = threading.Lock()
ROOMS = {}  # code -> {"host": WSClient, "guest": WSClient | None, "last_scene": dict | None}


def get_lan_ips():
    ips = []
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        if ip and not ip.startswith("127."):
            ips.append(ip)
        s.close()
    except OSError:
        pass
    try:
        out = subprocess.check_output(["ip", "-4", "addr", "show"], stderr=subprocess.DEVNULL, text=True)
        for m in re.findall(r"inet\s+(\d+\.\d+\.\d+\.\d+)/", out):
            if not m.startswith("127.") and m not in ips:
                ips.append(m)
    except Exception:
        pass
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if ip and not ip.startswith("127.") and ip not in ips:
                ips.append(ip)
    except OSError:
        pass
    return ips


class WSClient:
    def __init__(self, conn):
        self.conn = conn
        self.send_lock = threading.Lock()
        self.room = None
        self.role = None
        self.closed = False

    def send_json(self, obj):
        self.send_text(json.dumps(obj, separators=(",", ":")))

    def send_text(self, text: str):
        self._send_frame(0x1, text.encode("utf-8"))

    def send_pong(self, payload: bytes):
        self._send_frame(0xA, payload)

    def _send_frame(self, opcode: int, data: bytes):
        if self.closed:
            return
        header = bytearray([0x80 | opcode])
        length = len(data)
        if length < 126:
            header.append(length)
        elif length < 65536:
            header.append(126)
            header.extend(struct.pack("!H", length))
        else:
            header.append(127)
            header.extend(struct.pack("!Q", length))
        with self.send_lock:
            if self.closed:
                return
            try:
                self.conn.sendall(bytes(header) + data)
            except OSError:
                self.closed = True


def _recv_exact(sock, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise EOFError("WebSocket disconnected")
        buf.extend(chunk)
    return bytes(buf)


def read_ws_frame(sock):
    b1, b2 = _recv_exact(sock, 2)
    opcode = b1 & 0x0F
    masked = bool(b2 & 0x80)
    length = b2 & 0x7F
    if length == 126:
        length = struct.unpack("!H", _recv_exact(sock, 2))[0]
    elif length == 127:
        length = struct.unpack("!Q", _recv_exact(sock, 8))[0]
    mask_key = _recv_exact(sock, 4) if masked else b""
    payload = bytearray(_recv_exact(sock, length)) if length > 0 else bytearray()
    if masked and length > 0:
        for i in range(length):
            payload[i] ^= mask_key[i & 3]
    return opcode, bytes(payload)


def cleanup_client(client: WSClient):
    peer = None
    with ROOMS_LOCK:
        code = client.room
        if code and code in ROOMS:
            room = ROOMS[code]
            if room["host"] is client:
                peer = room.get("guest")
                del ROOMS[code]
            elif room.get("guest") is client:
                room["guest"] = None
                peer = room.get("host")
        client.room = None
        client.role = None
    if peer and not peer.closed:
        peer.send_json({"type": "peer_left"})


def get_rooms_snapshot():
    with ROOMS_LOCK:
        out = []
        dead = []
        for code, r in ROOMS.items():
            if r["host"].closed:
                dead.append(code)
                continue
            guest = r.get("guest")
            has_guest = guest is not None and not guest.closed
            out.append({"room": code, "full": has_guest})
        for code in dead:
            del ROOMS[code]
        return out


def handle_ws_message(client: WSClient, raw_text: str):
    try:
        msg = json.loads(raw_text)
    except ValueError:
        return
    if not isinstance(msg, dict):
        return
    mtype = msg.get("type")

    if mtype == "ping":
        client.send_json({"type": "pong", "t": msg.get("t", 0)})
        return

    if mtype == "create":
        cleanup_client(client)
        with ROOMS_LOCK:
            for _ in range(50):
                code = str(random.randint(1000, 9999))
                if code not in ROOMS:
                    break
            ROOMS[code] = {"host": client, "guest": None, "last_scene": None}
            client.room = code
            client.role = "host"
        client.send_json({"type": "created", "room": code})
        return

    if mtype == "join":
        code = str(msg.get("room", "")).strip()
        cleanup_client(client)
        host_peer = None
        last_scene = None
        err = None
        with ROOMS_LOCK:
            room = ROOMS.get(code)
            if not room or room["host"].closed:
                err = "Room not found"
            elif room.get("guest") is not None and not room["guest"].closed:
                err = "Room is full"
            else:
                room["guest"] = client
                client.room = code
                client.role = "client"
                host_peer = room["host"]
                last_scene = room.get("last_scene")
        if err:
            client.send_json({"type": "error", "msg": err})
        else:
            client.send_json({"type": "joined", "room": code})
            if last_scene:
                client.send_json({"type": "scene", "data": last_scene})
            if host_peer:
                host_peer.send_json({"type": "peer_joined"})
        return

    if mtype == "leave":
        cleanup_client(client)
        return

    # Save latest scene on room so late joiners sync immediately
    if mtype == "scene" and client.role == "host":
        with ROOMS_LOCK:
            room = ROOMS.get(client.room)
            if room:
                room["last_scene"] = msg.get("data")

    # Relay game messages (input, state, scene) to peer in same room
    peer = None
    with ROOMS_LOCK:
        room = ROOMS.get(client.room)
        if room:
            peer = room["guest"] if client.role == "host" else room["host"]
    if peer and not peer.closed:
        peer.send_text(raw_text)


class WebGameHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_port = 8081

    def log_message(self, format, *args):
        print(f"[{self.address_string()}] {format % args}", flush=True)

    def _resolve_path(self):
        rel = unquote(self.path.split("?", 1)[0]).lstrip("/")
        if not rel:
            rel = "index.html"
        full = os.path.realpath(os.path.join(WEB_DIR, rel))
        if not full.startswith(os.path.realpath(WEB_DIR) + os.sep) and full != os.path.realpath(WEB_DIR):
            return None
        if os.path.isdir(full):
            full = os.path.join(full, "index.html")
        if not os.path.isfile(full):
            return None
        return full

    def _handle_websocket(self):
        key = self.headers.get("Sec-WebSocket-Key")
        if not key:
            self.send_error(HTTPStatus.BAD_REQUEST, "Missing Sec-WebSocket-Key")
            return
        accept = base64.b64encode(hashlib.sha1((key.strip() + WS_GUID).encode("ascii")).digest()).decode("ascii")
        self.send_response(HTTPStatus.SWITCHING_PROTOCOLS)
        self.send_header("Upgrade", "websocket")
        self.send_header("Connection", "Upgrade")
        self.send_header("Sec-WebSocket-Accept", accept)
        self.end_headers()

        client = WSClient(self.connection)
        self.connection.settimeout(None)
        try:
            self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        except OSError:
            pass
        try:
            while True:
                opcode, payload = read_ws_frame(self.connection)
                if opcode == 0x8:
                    break
                elif opcode == 0x9:
                    client.send_pong(payload)
                elif opcode == 0x1:
                    handle_ws_message(client, payload.decode("utf-8", errors="replace"))
        except (EOFError, OSError):
            pass
        finally:
            client.closed = True
            cleanup_client(client)
            self.close_connection = True

    def _send_json(self, obj):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, send_body: bool):
        path_only = self.path.split("?", 1)[0]
        if path_only == "/ws" and self.headers.get("Upgrade", "").lower() == "websocket":
            self._handle_websocket()
            return
        if path_only == "/lan-info":
            self._send_json({"ips": get_lan_ips(), "port": self.server_port, "rooms": get_rooms_snapshot()})
            return
        if path_only == "/lan-rooms":
            self._send_json({"rooms": get_rooms_snapshot()})
            return

        full = self._resolve_path()
        if not full:
            self.send_error(HTTPStatus.NOT_FOUND, "File not found")
            return

        ext = os.path.splitext(full)[1].lower()
        ctype, _ = mimetypes.guess_type(full)
        if not ctype:
            ctype = "application/octet-stream"

        stat = os.stat(full)
        cache_key = (full, stat.st_mtime_ns, stat.st_size)
        etag = ETAG_CACHE.get(cache_key)
        if not etag:
            etag = f'"{hashlib.md5(f"{stat.st_mtime_ns}-{stat.st_size}".encode()).hexdigest()[:16]}"'
            ETAG_CACHE[cache_key] = etag

        if self.headers.get("If-None-Match") == etag:
            self.send_response(HTTPStatus.NOT_MODIFIED)
            self.send_header("ETag", etag)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        accept_enc = self.headers.get("Accept-Encoding", "")
        range_hdr = self.headers.get("Range")
        use_gzip = ("gzip" in accept_enc) and (ext in COMPRESSIBLE_EXTS) and not range_hdr

        if use_gzip:
            payload = GZIP_CACHE.get(cache_key)
            if payload is None:
                with open(full, "rb") as f:
                    payload = gzip.compress(f.read(), compresslevel=6)
                GZIP_CACHE[cache_key] = payload
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Encoding", "gzip")
            self.send_header("Vary", "Accept-Encoding")
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("ETag", etag)
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            if send_body:
                self.wfile.write(payload)
            return

        with open(full, "rb") as f:
            raw = f.read()

        total = len(raw)
        start, end = 0, total - 1
        status = HTTPStatus.OK

        if range_hdr and range_hdr.startswith("bytes="):
            spec = range_hdr[6:].split(",")[0].strip()
            s_str, e_str = spec.split("-", 1)
            if s_str:
                start = int(s_str)
                end = int(e_str) if e_str else total - 1
            elif e_str:
                start = max(0, total - int(e_str))
            if start > end or start >= total:
                self.send_response(HTTPStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
                self.send_header("Content-Range", f"bytes */{total}")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            end = min(end, total - 1)
            status = HTTPStatus.PARTIAL_CONTENT

        slice_bytes = raw[start : end + 1]
        self.send_response(status)
        if status == HTTPStatus.PARTIAL_CONTENT:
            self.send_header("Content-Range", f"bytes {start}-{end}/{total}")
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(slice_bytes)))
        self.send_header("ETag", etag)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        if send_body:
            self.wfile.write(slice_bytes)

    def do_HEAD(self):
        self._send_file(send_body=False)

    def do_GET(self):
        self._send_file(send_body=True)


def main():
    parser = argparse.ArgumentParser(description="Serve DOMESTIQUE BASTON Web + LAN WebSocket server")
    parser.add_argument("--host", default="0.0.0.0", help="Bind address (default: 0.0.0.0)")
    parser.add_argument("--port", type=int, default=8081, help="Port (default: 8081)")
    args = parser.parse_args()
    WebGameHandler.server_port = args.port

    for fname in os.listdir(WEB_DIR):
        fpath = os.path.join(WEB_DIR, fname)
        if os.path.isfile(fpath) and os.path.splitext(fname)[1].lower() in COMPRESSIBLE_EXTS:
            st = os.stat(fpath)
            key = (fpath, st.st_mtime_ns, st.st_size)
            with open(fpath, "rb") as f:
                GZIP_CACHE[key] = gzip.compress(f.read(), compresslevel=6)

    server = ThreadingHTTPServer((args.host, args.port), WebGameHandler)
    print(f"Serving DOMESTIQUE BASTON at http://127.0.0.1:{args.port}/", flush=True)
    for ip in get_lan_ips():
        print(f"LAN URL (Phone/Tablet/PC on same Wi-Fi): http://{ip}:{args.port}/", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
