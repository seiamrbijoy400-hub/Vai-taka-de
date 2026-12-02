#!/usr/bin/env python3
"""Patch web/index.pck with updated GDScripts from SCRIPTS/ (Godot 3.5.3 GDPC v1)."""
import hashlib
import os
import re
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PCK_PATH = os.path.join(ROOT, "web", "index.pck")
HTML_PATH = os.path.join(ROOT, "web", "index.html")
WASM_PATH = os.path.join(ROOT, "web", "godot.wasm")

PATCH_SCRIPTS = [
    "SCRIPTS/PreloadScript01.gd",
    "SCRIPTS/Characters/player.gd",
    "SCRIPTS/World/Fade_scene.gd",
    "SCRIPTS/World/Title_screen.gd",
    "SCRIPTS/World/Start_screen.gd",
    "SCRIPTS/World/Cornillaud.gd",
    "SCRIPTS/World/Option_screen.gd",
    "SCRIPTS/World/Tuto.gd",
    "SCRIPTS/World/Credits.gd",
    "SCRIPTS/World/Win_Screen.gd",
    "SCRIPTS/World/BASTON.gd",
]


def pad_path(res_path: str) -> bytes:
    raw = res_path.encode("utf-8") + b"\x00"
    rem = len(raw) % 4
    if rem:
        raw += b"\x00" * (4 - rem)
    return raw


def read_pck(path: str):
    with open(path, "rb") as f:
        data = f.read()
    magic = data[:4]
    if magic != b"GDPC":
        raise ValueError(f"Unexpected PCK magic: {magic!r}")
    ver, maj, minr, pat = struct.unpack("<IIII", data[4:20])
    count = struct.unpack("<I", data[84:88])[0]
    pos = 88
    files = {}
    order = []
    for _ in range(count):
        plen = struct.unpack("<I", data[pos : pos + 4])[0]
        pos += 4
        res_path = data[pos : pos + plen].rstrip(b"\x00").decode("utf-8")
        pos += plen
        off, sz = struct.unpack("<QQ", data[pos : pos + 16])
        pos += 32  # skip offset(8) + size(8) + md5(16)
        files[res_path] = data[off : off + sz]
        order.append(res_path)
    return (ver, maj, minr, pat), order, files


def write_pck(path: str, version_tuple, order, files) -> None:
    ver, maj, minr, pat = version_tuple
    header = b"GDPC" + struct.pack("<IIII", ver, maj, minr, pat) + (b"\x00" * 64)

    # Calculate index size first
    index_size = 4
    padded_paths = {}
    for res_path in order:
        pp = pad_path(res_path)
        padded_paths[res_path] = pp
        index_size += 4 + len(pp) + 8 + 8 + 16

    data_offset = len(header) + index_size
    if data_offset % 16 != 0:
        data_offset += 16 - (data_offset % 16)

    index_buf = bytearray(struct.pack("<I", len(order)))
    body_buf = bytearray(b"\x00" * (data_offset - (len(header) + index_size)))
    cur_off = data_offset

    for res_path in order:
        content = files[res_path]
        pp = padded_paths[res_path]
        md5 = hashlib.md5(content).digest()
        index_buf += struct.pack("<I", len(pp))
        index_buf += pp
        index_buf += struct.pack("<QQ", cur_off, len(content))
        index_buf += md5

        body_buf += content
        cur_off += len(content)
        pad = (16 - (cur_off % 16)) % 16
        if pad:
            body_buf += b"\x00" * pad
            cur_off += pad

    tmp_path = path + ".tmp"
    with open(tmp_path, "wb") as f:
        f.write(header)
        f.write(index_buf)
        f.write(body_buf)
    os.replace(tmp_path, path)


def update_html_sizes() -> None:
    if not os.path.exists(HTML_PATH):
        return
    pck_size = os.path.getsize(PCK_PATH)
    wasm_size = os.path.getsize(WASM_PATH)
    with open(HTML_PATH, "r", encoding="utf-8") as f:
        html = f.read()
    html = re.sub(r'"godot\.wasm":\s*\d+', f'"godot.wasm": {wasm_size}', html)
    html = re.sub(r'"index\.pck":\s*\d+', f'"index.pck": {pck_size}', html)
    with open(HTML_PATH, "w", encoding="utf-8") as f:
        f.write(html)


def main() -> None:
    version_tuple, order, files = read_pck(PCK_PATH)
    drop_set = set()
    for rel in PATCH_SCRIPTS:
        drop_set.add(f"res://{rel}.remap")
        drop_set.add(f"res://{rel[:-3]}.gdc")

    new_order = [p for p in order if p not in drop_set and p not in {f"res://{r}" for r in PATCH_SCRIPTS}]
    new_files = {p: files[p] for p in new_order}

    for rel in PATCH_SCRIPTS:
        src = os.path.join(ROOT, rel)
        with open(src, "rb") as f:
            content = f.read()
        res_path = f"res://{rel}"
        new_order.append(res_path)
        new_files[res_path] = content
        print(f"Injected {res_path} ({len(content)} bytes)")

    write_pck(PCK_PATH, version_tuple, new_order, new_files)
    update_html_sizes()
    print(f"Patched {PCK_PATH}: {len(new_order)} files, {os.path.getsize(PCK_PATH)} bytes")


if __name__ == "__main__":
    main()
