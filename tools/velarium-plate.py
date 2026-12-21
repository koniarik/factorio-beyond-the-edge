#!/usr/bin/env python3
"""Writes Stargate Network's velarium plate icon: the base game's iron plate, recoloured.

    python3 tools/velarium-plate.py

Reads base/graphics/icons/iron-plate.png from the game (FACTORIO_DATA overrides the default
install) and writes stargate-network/graphics/icons/velarium-plate.png. The whole strip is
recoloured, so the icon keeps the iron plate's mipmaps (64, 32, 16, and 8 px) and its alpha.

Each pixel's colour is replaced by a colour picked by its brightness (CURVE): shadows near black,
mid tones a dark blue, and highlights cyan. The game's icon tint cannot do that. It multiplies every
pixel by one colour, so shadows and highlights take the same hue (docs/dev/generated-assets.md,
"Tinting a vanilla icon"). The curve was read off the picture the user approved on 2026-12-21
(markup/velarium-ore-recolour.png, "Plate, recoloured"), whose script was not kept.

Factorio's terms allow works derived from its assets in a mod (stargate-network/PLAN.md, "Icons").
Uses only the standard library.
"""
import os
import struct
import zlib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
FACTORIO_DATA = Path(os.environ.get("FACTORIO_DATA", "/Applications/factorio.app/Contents/data"))
SOURCE = FACTORIO_DATA / "base/graphics/icons/iron-plate.png"
TARGET = REPO / "stargate-network/graphics/icons/velarium-plate.png"

# The plate's colour at each brightness of the iron plate (0 to 255, every 16 levels, and 255).
CURVE = [
    (0, (5, 5, 6)), (16, (6, 6, 7)), (32, (7, 7, 8)), (48, (11, 12, 14)), (64, (15, 18, 20)), (80, (16, 20, 24)),
    (96, (17, 24, 30)), (112, (18, 29, 38)), (128, (18, 36, 50)), (144, (19, 44, 62)), (160, (22, 56, 80)),
    (176, (30, 71, 99)), (192, (41, 92, 122)), (208, (57, 116, 147)), (224, (80, 148, 178)), (240, (105, 181, 208)),
    (255, (130, 214, 235)),
]


def read_png(path):
    """Returns (width, height, rows of RGBA bytes) for an 8-bit, non-interlaced RGBA PNG."""
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", path
    pos, idat = 8, b""
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or color != 6 or interlace:
                raise ValueError(f"{path}: expected an 8-bit RGBA PNG without interlacing")
        elif kind == b"IDAT":
            idat += body
    raw = zlib.decompress(idat)
    stride = width * 4
    rows, previous = [], bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        kind, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        for i in range(stride):
            left = line[i - 4] if i >= 4 else 0
            up = previous[i]
            corner = previous[i - 4] if i >= 4 else 0
            if kind == 1:
                line[i] = (line[i] + left) & 255
            elif kind == 2:
                line[i] = (line[i] + up) & 255
            elif kind == 3:
                line[i] = (line[i] + (left + up) // 2) & 255
            elif kind == 4:
                p = left + up - corner
                pa, pb, pc = abs(p - left), abs(p - up), abs(p - corner)
                line[i] = (line[i] + (left if pa <= pb and pa <= pc else up if pb <= pc else corner)) & 255
        previous = line
        rows.append(line)
    return width, height, rows


def write_png(path, rows):
    raw = b"".join(b"\x00" + bytes(row) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]) // 4, len(rows), 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def recolour(brightness):
    """The curve's colour at `brightness`, between its two nearest points."""
    for (a, low), (b, high) in zip(CURVE, CURVE[1:]):
        if brightness <= b:
            t = (brightness - a) / (b - a)
            return tuple(round(low[c] + (high[c] - low[c]) * t) for c in range(3))
    return CURVE[-1][1]


def main():
    width, height, rows = read_png(SOURCE)
    for row in rows:
        for x in range(width):
            r, g, b, a = row[x * 4:x * 4 + 4]
            # Pixels with no alpha stay as they are, so the file changes only where the icon is.
            if a:
                row[x * 4:x * 4 + 3] = bytes(recolour(0.299 * r + 0.587 * g + 0.114 * b))
    write_png(TARGET, rows)
    print(f"wrote {TARGET.relative_to(REPO)} ({width} by {height})")


if __name__ == "__main__":
    main()
