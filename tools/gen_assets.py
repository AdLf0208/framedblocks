#!/usr/bin/env python3
"""Generate FramedBlocks' original blueprint item icons (16x16 RGBA PNG).

These icons are the port's own pixel art: the blueprint sheet silhouette, the
fold highlight and the schematic sketch are drawn here from scratch. They do
not reuse any pixel, alpha mask or palette from Minecraft's `item/paper.png`
or any other Mojang asset (review of PR #4016: the earlier icons were the
vanilla paper silhouette recoloured blue).

Usage:
    python3 tools/gen_assets.py           # write the two PNGs
    python3 tools/gen_assets.py --check   # exit 1 if the files differ
"""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ITEM_TEX = ROOT / "assets/framedblocks/textures/item"

# Own palette (RGBA). No Mojang colour is copied.
PALETTE = {
    ".": (0, 0, 0, 0),
    "B": (22, 54, 124, 255),   # sheet border, dark ink blue
    "D": (38, 96, 178, 255),   # blueprint field
    "L": (78, 140, 220, 255),  # lighter grid rules
    "G": (122, 176, 240, 255), # rolled bottom edge highlight
    "C": (176, 222, 255, 255), # pale schematic outline
    "W": (246, 250, 255, 255), # chalk marks
}

# A folded sheet with a rolled bottom edge: 14x12, x=2..13, y=2..13, with a
# folded top-right corner and three ruled rows. Own silhouette (not the
# vanilla paper oval).
UNWRITTEN = [
    "................",
    "................",
    "..BBBBBBBBBBB...",
    "..BDDDDDDDDGB...",
    "..BDDDDDDDDDBB..",
    "..BDLLLLLLDDDB..",
    "..BDDDDDDDDDDB..",
    "..BDLLLLLLDDDB..",
    "..BDDDDDDDDDDB..",
    "..BDLLLLLLDDDB..",
    "..BDDDDDDDDDDB..",
    "..BBBBBBBBBBBB..",
    "..BGGGGGGGGGGB..",
    "..BBBBBBBBBBBB..",
    "................",
    "................",
]

# The same sheet with a small floor-plan sketch in chalk on the field.
WRITTEN = [
    "................",
    "................",
    "..BBBBBBBBBBB...",
    "..BDDDDDDDDGB...",
    "..BDDDDDDDDDBB..",
    "..BDCCCCCCDDDB..",
    "..BDCWWWWCDDDB..",
    "..BDCWDWDCDDDB..",
    "..BDCWWWWCDDDB..",
    "..BDCCCCCCDDDB..",
    "..BDDDDDDDDDDB..",
    "..BBBBBBBBBBBB..",
    "..BGGGGGGGGGGB..",
    "..BBBBBBBBBBBB..",
    "................",
    "................",
]


def _chunk(kind: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + kind
        + data
        + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    )


def _png(rows: list[str]) -> bytes:
    if len(rows) != 16 or any(len(row) != 16 for row in rows):
        raise ValueError("each icon must be a 16x16 grid")
    raw = bytearray()
    for row in rows:
        raw.append(0)  # filter: none
        for cell in row:
            raw.extend(PALETTE[cell])
    header = struct.pack(">IIBBBBB", 16, 16, 8, 6, 0, 0, 0)  # 8-bit RGBA
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _chunk(b"IEND", b"")
    )


FILES = {
    "framed_blueprint.png": _png(UNWRITTEN),
    "framed_blueprint_written.png": _png(WRITTEN),
}


def main() -> int:
    check = "--check" in sys.argv[1:]
    failed = False
    for name, data in FILES.items():
        path = ITEM_TEX / name
        if check:
            current = path.read_bytes() if path.exists() else b""
            if current != data:
                print(f"differs: {path.relative_to(ROOT)}")
                failed = True
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)} ({len(data)} bytes)")
    if check:
        print("OK" if not failed else "STALE")
        return 1 if failed else 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
