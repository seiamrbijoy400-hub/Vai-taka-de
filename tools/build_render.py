#!/usr/bin/env python3
"""Render.com build script: fetches Godot 3.5.3 Web runtime + db.pck and patches with local scripts."""
import io
import os
import shutil
import struct
import subprocess
import sys
import urllib.request
import zipfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB_DIR = os.path.join(ROOT, "web")
TPZ_URL = "https://github.com/godotengine/godot/releases/download/3.5.3-stable/Godot_v3.5.3-stable_export_templates.tpz"
PCK_URL = "https://github.com/DomestiqueBaston/DOMESTIQUE_BASTON/releases/download/v1.1/db.pck"


def resolve_url(url: str):
    req = urllib.request.Request(url, method="HEAD")
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.geturl(), int(resp.headers["Content-Length"])


def fetch_range(url: str, start: int, end: int) -> bytes:
    req = urllib.request.Request(url, headers={"Range": f"bytes={start}-{end}"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def main():
    os.makedirs(WEB_DIR, exist_ok=True)
    shutil.copy2(os.path.join(ROOT, "icon_v02.png"), os.path.join(WEB_DIR, "favicon.png"))
    shutil.copy2(os.path.join(ROOT, "icon256.png"), os.path.join(WEB_DIR, "icon-256.png"))

    final_url, total_size = resolve_url(TPZ_URL)
    tail_size = min(65536 + 22, total_size)
    tail = fetch_range(final_url, total_size - tail_size, total_size - 1)
    eocd_idx = tail.rfind(b"PK\x05\x06")
    cd_size, cd_offset = struct.unpack("<II", tail[eocd_idx + 12 : eocd_idx + 20])
    cd_data = fetch_range(final_url, cd_offset, cd_offset + cd_size - 1)

    pos = 0
    target = None
    while pos < len(cd_data):
        comp_method, comp_size, _uncomp, name_len, extra_len, comment_len, local_offset = struct.unpack(
            "<HxxxxxxxxIIHHHxxxxxxxxI", cd_data[pos + 10 : pos + 46]
        )
        name = cd_data[pos + 46 : pos + 46 + name_len].decode("utf-8", errors="replace")
        if name == "templates/webassembly_release.zip":
            target = (comp_method, comp_size, local_offset)
            break
        pos += 46 + name_len + extra_len + comment_len

    comp_method, comp_size, local_offset = target
    chunk = fetch_range(final_url, local_offset, local_offset + 30 + 256 + comp_size - 1)
    l_name_len, l_extra_len = struct.unpack("<HH", chunk[26:30])
    comp_bytes = chunk[30 + l_name_len + l_extra_len : 30 + l_name_len + l_extra_len + comp_size]
    inner_zip = comp_bytes if comp_method == 0 else zlib.decompress(comp_bytes, -zlib.MAX_WBITS)
    with zipfile.ZipFile(io.BytesIO(inner_zip)) as zf:
        zf.extractall(WEB_DIR)

    pck_url, _ = resolve_url(PCK_URL)
    with urllib.request.urlopen(pck_url, timeout=180) as resp, open(os.path.join(WEB_DIR, "index.pck"), "wb") as f:
        shutil.copyfileobj(resp, f, 1024 * 256)

    subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "patch_web_pck.py")])


if __name__ == "__main__":
    main()
