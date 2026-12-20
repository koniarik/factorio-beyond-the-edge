#!/usr/bin/env python3
"""Draw the heat glow of a critical gate (scripts/gate.lua shows it for the last 2 minutes).

An additive glow on the ring, as the game's camera sees it: brightest along the ring's stone band,
fading outwards and faintly over the opening, cut along the deck where the sunk ring meets it. The
script tints it from dull red to yellow-white and pulses it faster as the blast nears. Standard
library only; a rerun writes the same file.

    python3 generate.py      writes heat-glow.png beside this script
"""

import math
import struct
import zlib
from pathlib import Path

PX = 32  # pixels a tile; drawn at scale 1
WIDTH, HEIGHT = 12 * PX, 11 * PX
# The ring on screen, in tiles from its centre (the building's centre): the opening's edge, measured
# on the veil sheets (half width 4.55, half height 3.9), and the stone band's outer edge, in the same
# proportion. The deck line, where the sunk ring meets the deck, 2.85 tiles below the centre.
INNER = (4.55, 3.9)
OUTER = (5.6, 4.8)
DECK = 2.85
# The sprite's centre, in tiles from its top left corner: the ring's centre.
CX, CY = 6.0, 5.6
HOT = (255, 214, 150)
COOL = (255, 96, 24)


def pixel(px, py):
    x, y = (px + 0.5) / PX - CX, (py + 0.5) / PX - CY
    if y > DECK:
        return (0, 0, 0, 0)
    # Where the point lies across the ring: 0 at the opening's edge, 1 at the band's outer edge,
    # measured along the ray from the centre so the band keeps its ellipse.
    angle = math.atan2(y / INNER[1], x / INNER[0])
    r = math.hypot(x, y)
    ri = math.hypot(INNER[0] * math.cos(angle), INNER[1] * math.sin(angle))
    ro = math.hypot(OUTER[0] * math.cos(angle), OUTER[1] * math.sin(angle))
    u = (r - ri) / (ro - ri)
    if 0 <= u <= 1:
        glow = 0.75 + 0.25 * math.sin(u * math.pi)
    elif u > 1:
        glow = 0.75 * math.exp(-((u - 1) / 0.45) ** 2)
    else:
        # Over the opening: a faint haze, strongest near the edge.
        glow = 0.75 * math.exp(-((-u) / 0.18) ** 2) + 0.08
    # Softened along the deck, so the cut does not read as a hard line.
    glow *= min(1.0, (DECK - y) / 0.25)
    t = min(1.0, max(0.0, 0.5 + 0.5 * math.sin(min(1.0, max(0.0, u)) * math.pi)))
    colour = [round(c + (h - c) * t) for c, h in zip(COOL, HOT)]
    # Additive drawing ignores alpha for colour, so the fall-off is in the colour itself.
    return tuple(round(c * glow) for c in colour) + (round(255 * glow),)


def main():
    rows = [b"\x00" + b"".join(bytes(pixel(x, y)) for x in range(WIDTH)) for y in range(HEIGHT)]

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    out = Path(__file__).resolve().parent / "heat-glow.png"
    out.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    main()
