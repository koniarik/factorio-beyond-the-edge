#!/usr/bin/env python3
"""The Fulgoran glyphs of Stargate Network: their icons and the Lua table the mod reads.

The 32 coordinate glyphs come from the script specification
(stargate-network/docs/fulgoran-language.md). Points of origin are other characters from the
same Unicode blocks (Tifinagh and Carian): one fixed glyph per Space Age planet, and a pool for
planets added by other mods. Characters that read as Latin or Greek letters, digits, or
punctuation are left out of the pool, as are those that look like one of the 32 coordinate glyphs
and U+2D63 (the emblem of the Amazigh flag).

    python3 generate.py lua      writes ../../prototypes/glyphs.lua
    python3 generate.py render   draws the icons into this folder (glyph-<nn>.png, origin-<code point>.png)

`render` first checks that the Noto fonts macOS ships map every needed code point (their cmap
tables), then opens tools/glyph-render.html in headless Chrome (CHROME overrides the path), which
draws the glyphs at one shared scale, screenshots one transparent atlas, and slices it here.
Headless Chrome needs a Unix socket, so run it outside the Claude Code sandbox. Standard library only.
"""

from __future__ import annotations

import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import urllib.parse
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
SPEC = REPO / "stargate-network" / "docs" / "fulgoran-language.md"
LUA = HERE.parent.parent / "prototypes" / "glyphs.lua"
SIZE = 64
COLUMNS = 16
PAGE = REPO / "tools" / "glyph-render.html"
FONTS = {
    "tifinagh": Path("/System/Library/Fonts/Supplemental/NotoSansTifinagh-Regular.otf"),
    "carian": Path("/System/Library/Fonts/Supplemental/NotoSansCarian-Regular.ttf"),
}
CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

# Hand-picked addresses that describe each planet in the script, each starting with its Fulgoran
# name (stargate-network/PLAN.md). Written as glyphs, so the table reads like the plan.
ADDRESSES = {
    "nauvis": "ⵔⵤⵛ𐊬ⴲⵏ",
    "vulcanus": "ⵔⵉⴲⴹⵛⴽ",
    "gleba": "ⵔⵤⵘⵛⵐⵡ",
    "fulgora": "ⵔⵢⴽⴰⵂ𐋂",
    "aquilo": "ⵔⵉⵐⴹⵛ𐊺",
}
# Points of origin for the Space Age planets.
ORIGINS = {"nauvis": 0x2D36, "vulcanus": 0x2D5E, "gleba": 0x2D44, "fulgora": 0x102C7, "aquilo": 0x2D65}
# Assigned characters of the two blocks that fonts draw as letters on their own.
ASSIGNED = list(range(0x2D30, 0x2D68)) + list(range(0x102A0, 0x102D1))
# Lookalikes kept out of the pool: Latin or Greek letters, digits, punctuation, the Amazigh emblem,
# and characters that look like coordinate glyphs (U+102A8 like core, U+102B8 like barrier, U+102C0
# like vessel, U+2D34 like hold; U+2D3B reads as a division sign and U+2D4C as a number sign).
EXCLUDED = {
    0x102A8, 0x102B8, 0x102C0, 0x2D34, 0x2D3B, 0x2D4C,
    0x2D37, 0x2D38, 0x2D3A, 0x2D41, 0x2D45, 0x2D46, 0x2D48, 0x2D51, 0x2D52, 0x2D53, 0x2D55, 0x2D57,
    0x2D5D, 0x2D5F, 0x2D63, 0x2D66, 0x2D67,
    0x102A0, 0x102A1, 0x102A2, 0x102A3, 0x102A4, 0x102A5, 0x102A6, 0x102A9, 0x102AA, 0x102AB, 0x102AF,
    0x102B0, 0x102B1, 0x102B2, 0x102B3, 0x102B4, 0x102B5, 0x102B6, 0x102BC, 0x102BD, 0x102C1, 0x102C9,
    0x102CC, 0x102CD, 0x102CE, 0x102CF,
}


def coordinates():
    """The 32 glyphs, in script order, as (number, code point, keyword) from the specification's tables."""
    rows = re.findall(r"^\| (\d\d) \| \S+ \| `U\+([0-9A-F]+)` \| [^|]+\| [^|]+\| (\w+) \|", SPEC.read_text(), re.M)
    glyphs = [(int(n), int(cp, 16), keyword) for n, cp, keyword in rows]
    if [n for n, _, _ in glyphs] != list(range(1, 33)):
        sys.exit(f"expected glyphs 01 to 32 in {SPEC}, found {[n for n, _, _ in glyphs]}")
    return glyphs


def addresses(glyphs):
    number = {chr(cp): n for n, cp, _ in glyphs}
    result = {}
    for planet, text in ADDRESSES.items():
        result[planet] = [number[ch] for ch in text]
        if len(set(result[planet])) != 6:
            sys.exit(f"{planet}: an address needs six different glyphs")
    return result


def pool(glyphs):
    used = {cp for _, cp, _ in glyphs} | set(ORIGINS.values())
    return [cp for cp in ASSIGNED if cp not in used and cp not in EXCLUDED]


def cmap(path):
    """The set of code points a TrueType or OpenType font maps (cmap formats 4 and 12)."""
    data = path.read_bytes()
    tables = {data[12 + 16 * i:16 + 16 * i]: struct.unpack(">II", data[20 + 16 * i:28 + 16 * i])
              for i in range(struct.unpack(">H", data[4:6])[0])}
    base = tables[b"cmap"][0]
    mapped = set()
    for i in range(struct.unpack(">H", data[base + 2:base + 4])[0]):
        offset = base + struct.unpack(">I", data[base + 8 + 8 * i:base + 12 + 8 * i])[0]
        fmt = struct.unpack(">H", data[offset:offset + 2])[0]
        if fmt == 4:
            count = struct.unpack(">H", data[offset + 6:offset + 8])[0] // 2
            ends = struct.unpack(f">{count}H", data[offset + 14:offset + 14 + 2 * count])
            starts = struct.unpack(f">{count}H", data[offset + 16 + 2 * count:offset + 16 + 4 * count])
            deltas = struct.unpack(f">{count}h", data[offset + 16 + 4 * count:offset + 16 + 6 * count])
            ranges_at = offset + 16 + 6 * count
            ranges = struct.unpack(f">{count}H", data[ranges_at:ranges_at + 2 * count])
            for k in range(count):
                for cp in range(starts[k], ends[k] + 1):
                    if cp == 0xFFFF:
                        continue
                    if ranges[k]:
                        at = ranges_at + 2 * k + ranges[k] + 2 * (cp - starts[k])
                        glyph = struct.unpack(">H", data[at:at + 2])[0]
                        glyph = (glyph + deltas[k]) % 65536 if glyph else 0
                    else:
                        glyph = (cp + deltas[k]) % 65536
                    if glyph:
                        mapped.add(cp)
        elif fmt == 12:
            groups = struct.unpack(">I", data[offset + 12:offset + 16])[0]
            for k in range(groups):
                start, end, glyph = struct.unpack(">III", data[offset + 16 + 12 * k:offset + 28 + 12 * k])
                mapped.update(cp for cp in range(start, end + 1) if glyph + (cp - start))
    return mapped


def check_coverage(items):
    """Fails unless the font each glyph is drawn from (Carian above U+FFFF, else Tifinagh) maps it."""
    maps = {name: cmap(path) for name, path in FONTS.items()}
    missing = [f"{name} U+{cp:X}" for name, cp in items if cp not in maps["carian" if cp >= 0x10000 else "tifinagh"]]
    if missing:
        sys.exit(f"the fonts do not draw: {', '.join(missing)}")


def specs(glyphs):
    items = [[f"glyph-{n:02d}", cp] for n, cp, _ in glyphs]
    items += [[f"origin-{cp:X}", cp] for cp in sorted(set(ORIGINS.values()) | set(pool(glyphs)))]
    return items


def write_lua(glyphs):
    lines = [
        "-- Generated by graphics/glyphs/generate.py from stargate-network/docs/fulgoran-language.md.",
        "-- Edit the generator, not this file. Read by prototypes/signals.lua, prototypes/addresses.lua, and scripts/gui.lua.",
        "return {",
        "  -- The coordinate glyphs, in script order: glyph n is icon graphics/glyphs/glyph-<nn>.png.",
        "  coordinates = {",
    ]
    lines += [f'    {{code_point = 0x{cp:X}, keyword = "{keyword}"}},' for _, cp, keyword in glyphs]
    lines += ["  },", "  -- Hand-picked Space Age addresses, as coordinate glyph numbers.", "  addresses = {"]
    lines += [f"    {planet} = {{{', '.join(str(n) for n in nums)}}}," for planet, nums in addresses(glyphs).items()]
    lines += ["  },", "  -- Space Age points of origin: icon graphics/glyphs/origin-<code point>.png.", "  origins = {"]
    lines += [f"    {planet} = 0x{cp:X}," for planet, cp in ORIGINS.items()]
    lines += ["  },", "  -- Points of origin left for planets added by other mods, in code point order.", "  origin_pool = {"]
    pool_cps = pool(glyphs)
    for i in range(0, len(pool_cps), 8):
        lines.append("    " + " ".join(f"0x{cp:X}," for cp in pool_cps[i:i + 8]))
    lines += ["  }", "}", ""]
    LUA.write_text("\n".join(lines))
    print(f"wrote {LUA.relative_to(REPO)}: {len(glyphs)} glyphs, {len(pool_cps)} pooled origins")


def read_png(path):
    """Width, height, and RGBA rows of an 8-bit RGB or RGBA PNG, as headless Chrome writes them."""
    data = Path(path).read_bytes()
    pos, chunks, header = 8, [], None
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            chunks.append(body)
        pos += 12 + length
    width, height, depth, color, _, _, interlace = header
    # An RGB screenshot means the transparent background was ignored; every tile would look inked.
    if depth != 8 or color != 6 or interlace:
        sys.exit(f"{path}: unsupported PNG (depth {depth}, colour type {color}, interlace {interlace})")
    bpp = 4
    raw = zlib.decompress(b"".join(chunks))
    stride = width * bpp
    rows, previous = [], bytearray(stride)
    for y in range(height):
        kind = raw[y * (stride + 1)]
        line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            left = line[i - bpp] if i >= bpp else 0
            up = previous[i]
            corner = previous[i - bpp] if i >= bpp else 0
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
        rows.append(line)
        previous = line
    return width, height, rows


def write_png(path, size, rows):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def render(glyphs):
    items = specs(glyphs)
    check_coverage(items)
    rows_needed = -(-len(items) // COLUMNS)
    query = urllib.parse.urlencode({"atlas": SIZE, "columns": COLUMNS, "specs": json.dumps(items)})
    with tempfile.TemporaryDirectory() as work:
        shot = Path(work, "atlas.png")
        subprocess.run([CHROME, "--headless", "--disable-gpu", f"--user-data-dir={work}/profile", "--no-first-run",
                        "--no-default-browser-check", "--disable-crash-reporter", "--hide-scrollbars",
                        "--force-device-scale-factor=1", "--default-background-color=00000000",
                        "--virtual-time-budget=10000", f"--window-size={SIZE * COLUMNS},{SIZE * rows_needed}",
                        f"--screenshot={shot}", f"{PAGE.as_uri()}?{query}"],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        width, height, rows = read_png(shot)
    if width < SIZE * COLUMNS or height < SIZE * rows_needed:
        sys.exit(f"atlas is {width}x{height}, expected {SIZE * COLUMNS}x{SIZE * rows_needed}")
    tiles = {}
    for i, (name, _) in enumerate(items):
        x, y = (i % COLUMNS) * SIZE, (i // COLUMNS) * SIZE
        tiles[name] = [rows[y + r][x * 4:(x + SIZE) * 4] for r in range(SIZE)]
    blank = [name for name, tile in tiles.items() if not any(row[a] for row in tile for a in range(3, SIZE * 4, 4))]
    if len(blank) == len(tiles):
        sys.exit("the atlas is empty: the page failed (fonts not loaded, or the screenshot came too early)")
    if blank:
        sys.exit(f"drew nothing for: {', '.join(blank)}")
    # Only once every tile is good, so a failure never leaves a half-updated folder.
    for stale in HERE.glob("*.png"):
        if stale.stem not in tiles:
            stale.unlink()
    for name, tile in tiles.items():
        write_png(HERE / f"{name}.png", SIZE, tile)
    print(f"wrote {len(items)} icons in {HERE.relative_to(REPO)}")


def main():
    glyphs = coordinates()
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "lua":
        write_lua(glyphs)
    elif command == "render":
        render(glyphs)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
