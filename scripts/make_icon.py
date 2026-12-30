#!/usr/bin/env python3
"""Generate the 1024x1024 app icon using only the Python standard library.

The repository keeps no binary files, so CI runs this before building.
"""
import struct
import zlib
from pathlib import Path

S = 1024


def pixel(x, y):
    # Background: dark body, slightly lighter top band.
    r, g, b = (28, 28, 30) if y < 300 else (12, 12, 14)

    # Wide frame with gradient sky and a sun.
    fx0, fy0, fx1, fy1 = 90, 360, 934, 672
    if fx0 <= x <= fx1 and fy0 <= y <= fy1:
        border = x < fx0 + 14 or x > fx1 - 14 or y < fy0 + 14 or y > fy1 - 14
        if border:
            return (240, 240, 240)
        t = (y - fy0) / (fy1 - fy0)
        r = int(70 + 120 * t)
        g = int(110 + 70 * t)
        b = int(150 - 40 * t)
        if (x - 775) ** 2 + (y - 465) ** 2 <= 55 ** 2:
            return (255, 176, 66)
        return (r, g, b)

    # Orange shutter button with a white ring.
    d2 = (x - 512) ** 2 + (y - 830) ** 2
    if d2 <= 100 ** 2:
        return (255, 122, 26)
    if d2 <= 112 ** 2:
        return (255, 255, 255)

    return (r, g, b)


def main():
    rows = []
    for y in range(S):
        row = bytearray()
        row.append(0)  # filter type: none
        for x in range(S):
            row.extend(pixel(x, y))
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        c += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        return c

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", S, S, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6))
    png += chunk(b"IEND", b"")

    out = (Path(__file__).resolve().parent.parent
           / "QingKam" / "Assets.xcassets" / "AppIcon.appiconset" / "icon-1024.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(png)
    print(f"wrote {out} ({len(png)} bytes)")


if __name__ == "__main__":
    main()
