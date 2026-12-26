#!/usr/bin/env python3
"""Sinh icon-1024.png bằng thư viện chuẩn (không cần PIL).

Icon PNG là file binary nên không đẩy qua snapshot push được;
CI chạy script này trước khi build để tạo lại icon.
"""
import struct
import zlib
from pathlib import Path

S = 1024
COLORS = [(24, 119, 242), (225, 48, 108), (255, 0, 0),
          (0, 104, 255), (34, 158, 217), (238, 77, 45),
          (29, 185, 84), (88, 101, 242), (255, 149, 0)]
MARGIN, GAP = 150, 42
CELL = (S - 2 * MARGIN - 2 * GAP) // 3
RADIUS = 52


def in_rounded_rect(x, y, x0, y0, w, h, r):
    if x < x0 or x >= x0 + w or y < y0 or y >= y0 + h:
        return False
    cx = min(max(x, x0 + r), x0 + w - r - 1)
    cy = min(max(y, y0 + r), y0 + h - r - 1)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


rows = []
for y in range(S):
    t = y / S
    bg = (int(38 + 30 * t), int(32 + 20 * t), int(80 + 90 * t))
    row = bytearray()
    row.append(0)  # filter type None
    for x in range(S):
        pixel = bg
        for i, color in enumerate(COLORS):
            x0 = MARGIN + (i % 3) * (CELL + GAP)
            y0 = MARGIN + (i // 3) * (CELL + GAP)
            if in_rounded_rect(x, y, x0, y0, CELL, CELL, RADIUS):
                pixel = color
                break
        row.extend(pixel)
    rows.append(bytes(row))

raw = b"".join(rows)


def chunk(tag, data):
    return (struct.pack(">I", len(data)) + tag + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))


png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", S, S, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(raw, 6))
       + chunk(b"IEND", b""))

out = (Path(__file__).resolve().parent.parent
       / "EldFolder/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
out.parent.mkdir(parents=True, exist_ok=True)
out.write_bytes(png)
print(f"icon ok: {out} ({len(png)} bytes)")
