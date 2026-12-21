#!/usr/bin/env python3
"""Draws Stargate Network's velarium chain as a recipe flow (stargate-network/docs/velarium-chain.svg).

    python3 tools/velarium-graph.py

Items are cyan cards and the fluid a gold one, each with only its name and a note. Recipes are grey
boxes of their own between them, with their machine, time, and amounts, as Factorio's recipe views
draw them. A recipe with two products (resonance separation) is one box with two arrows out. The
first draft listed each item's recipe on its card, which made stable and unstable velarium look as
if each had a centrifuge recipe of its own (the user, 2026-12-21). The figures mirror
stargate-network/prototypes/velarium.lua and the README's "Velarium" section. Standard library only.
"""
import html
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "stargate-network/docs/velarium-chain.svg"
ITEM, FLUID, RECIPE = "item", "fluid", "recipe"

# id: (kind, column, row, title, lines). The chain runs down the first column to the separation, then
# along two lanes: stable velarium to plates, and unstable velarium to pellets, which turns back west.
NODES = {
    "chunk": (ITEM, 0, 0, "Velarium chunk", ["caught on the routes from Nauvis"]),
    "crushing": (RECIPE, 0, 1, "Crushing", ["crusher (space platform), 2 s", "1 chunk → 9 ore", "chunk back 30% of the time"]),
    "ore": (ITEM, 0, 2, "Velarium ore", []),
    "smelting": (RECIPE, 0, 3, "Smelting", ["any furnace, 12.8 s", "4 ore → 1 crude"]),
    "crude": (ITEM, 0, 4, "Crude velarium", []),
    "separation": (RECIPE, 1, 4, "Resonance separation", ["centrifuge, 12 s", "10 crude → 8 stable", "and 1 unstable, 20% of the time"]),
    "stable": (ITEM, 2, 3, "Stable velarium", []),
    "plating": (RECIPE, 3, 3, "Smelting", ["any furnace, 3.2 s", "1 stable → 1 plate"]),
    "plate": (ITEM, 4, 3, "Velarium plate", []),
    "unstable": (ITEM, 2, 5, "Unstable velarium", []),
    "quenching": (RECIPE, 3, 5, "Quenching", ["chemical plant, 2 s", "1 unstable + 20 light oil", "→ 10 liquid velarium"]),
    "liquid": (FLUID, 4, 5, "Liquid velarium", ["a fluid"]),
    "crystallization": (RECIPE, 4, 6.3, "Crystallization", ["chemical plant, 5 s", "10 liquid + 1 sulfur → 1 crystal"]),
    "crystal": (ITEM, 3, 6.3, "Velarium crystal", []),
    "encapsulation": (RECIPE, 2, 6.3, "Encapsulation", ["assembling machine, 10 s", "1 crystal + 2 plastic bars", "+ 1 steel plate → 100 pellets"]),
    "pellet": (ITEM, 1, 6.3, "Velarium pellet", ["does not spoil"]),
}
ARROWS = [("chunk", "crushing"), ("crushing", "ore"), ("ore", "smelting"), ("smelting", "crude"), ("crude", "separation"),
          ("separation", "stable"), ("separation", "unstable"), ("stable", "plating"), ("plating", "plate"),
          ("unstable", "quenching"), ("quenching", "liquid"), ("liquid", "crystallization"), ("crystallization", "crystal"),
          ("crystal", "encapsulation"), ("encapsulation", "pellet"), ("unstable", "stable")]
DASHED = {("unstable", "stable")}
LABELS = {("unstable", "stable"): "spoils in 30 min"}

W, LINE, PAD, GX, X0, Y0, ROW = 210, 15, 9, 56, 30, 84, 96
COLORS = {ITEM: ("#173a4a", "#2fd2ff"), FLUID: ("#4a3a12", "#ffb43a"), RECIPE: ("#2c2f34", "#8a9099")}


def main():
    geom = {}
    for key, (kind, column, row, _, lines) in NODES.items():
        h = PAD * 2 + 16 + LINE * len(lines)
        geom[key] = (X0 + column * (W + GX), Y0 + row * ROW, h)
    width = X0 * 2 + 5 * W + 4 * GX
    height = max(y + h for _, y, h in geom.values()) + 30
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height:.0f}" font-family="Helvetica, Arial, sans-serif">',
           '<rect width="100%" height="100%" fill="#1e1f22"/>',
           '<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">'
           '<path d="M0,0 L10,5 L0,10 z" fill="#9aa0a8"/></marker></defs>',
           f'<text x="{X0}" y="36" fill="#e6e6e6" font-size="21" font-weight="bold">The velarium chain</text>',
           f'<text x="{X0}" y="58" fill="#b0b0b0" font-size="13">Cyan: items. Gold: the fluid. Grey: recipes, with their machine, '
           'time, and amounts. Dashed: spoiling, not a recipe.</text>']
    centre = lambda k: (geom[k][0] + W / 2, geom[k][1] + geom[k][2] / 2)
    for source, target in ARROWS:
        (xs, ys, hs), (xd, yd, hd) = geom[source], geom[target]
        if xd > xs:  # east
            x1, y1, x2, y2 = xs + W, ys + hs / 2, xd - 2, yd + hd / 2
            mx = (x1 + x2) / 2
            path = f"M{x1},{y1} C{mx},{y1} {mx},{y2} {x2},{y2}"
        elif xd < xs:  # west
            x1, y1, x2, y2 = xs, ys + hs / 2, xd + W + 2, yd + hd / 2
            mx = (x1 + x2) / 2
            path = f"M{x1},{y1} C{mx},{y1} {mx},{y2} {x2},{y2}"
        elif yd > ys:  # down the same column
            x1, y1, x2, y2 = xs + W / 2, ys + hs, xd + W / 2, yd - 2
            path = f"M{x1},{y1} L{x2},{y2}"
        else:  # up the same column (spoiling): straight up the middle, clear of the separation's arrows
            x1, y1, x2, y2 = xs + W / 2, ys, xd + W / 2, yd + hd + 2
            path = f"M{x1},{y1} L{x2},{y2}"
        dash = ' stroke-dasharray="6,4"' if (source, target) in DASHED else ""
        out.append(f'<path d="{path}" fill="none" stroke="#2fd2ff" stroke-opacity="0.6" stroke-width="1.7"{dash} marker-end="url(#a)"/>')
        if (source, target) in LABELS:
            out.append(f'<text x="{x1 + 8}" y="{(y1 + y2) / 2 + 4}" fill="#b0b0b0" font-size="11">'
                       f'{html.escape(LABELS[(source, target)])}</text>')
    for key, (kind, _, _, title, lines) in NODES.items():
        x, y, h = geom[key]
        fill, stroke = COLORS[kind]
        radius = 3 if kind == RECIPE else 7
        out.append(f'<rect x="{x}" y="{y}" width="{W}" height="{h}" rx="{radius}" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>')
        out.append(f'<text x="{x + PAD}" y="{y + PAD + 13}" fill="#ffffff" font-size="13" font-weight="bold">{html.escape(title)}</text>')
        for n, line in enumerate(lines):
            out.append(f'<text x="{x + PAD}" y="{y + PAD + 16 + LINE * (n + 1)}" fill="#d6dbe0" font-size="11.5">{html.escape(line)}</text>')
    out.append("</svg>")
    OUT.write_text("\n".join(out) + "\n")
    print(f"wrote {OUT.relative_to(OUT.parents[2])}")


if __name__ == "__main__":
    main()
