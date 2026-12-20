#!/usr/bin/env python3
"""Draw the chevron glow (scripts/gate.lua lights one per encoded chevron).

A soft orange disc with a bright core, drawn additively over a chevron's tip, so it reads by day as
well as by night. Standard library only; a rerun writes the same file.

    python3 generate.py      writes chevron-glow.png beside this script
"""

import math
import struct
import zlib
from pathlib import Path

SIZE = 64
CORE = (255, 236, 196)
EDGE = (255, 120, 32)


def pixel(x, y):
    d = math.hypot(x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2) / (SIZE / 2)
    if d >= 1:
        return (0, 0, 0, 0)
    t = min(1.0, d / 0.35)
    colour = [round(c + (e - c) * t) for c, e in zip(CORE, EDGE)]
    # Additive drawing ignores alpha for colour, so the fall-off is in the colour itself: a bright
    # core out to a third of the radius, then a wide halo that still shows on a sunlit ring.
    fade = 1.0 if d < 0.2 else (1 - (d - 0.2) / 0.8) ** 1.1
    return tuple(round(c * fade) for c in colour) + (round(255 * fade),)


def main():
    rows = [b"\x00" + b"".join(bytes(pixel(x, y)) for x in range(SIZE)) for y in range(SIZE)]

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    out = Path(__file__).resolve().parent / "chevron-glow.png"
    out.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))
    print(f"wrote {out.name}")


if __name__ == "__main__":
    main()
