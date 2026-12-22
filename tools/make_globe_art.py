"""Writes the static art for the globe menu map (Home): night sky, bats and crows. The ground
(grass and road) is built from painted textures by tools/globe_sheet/build_ground.gd. Everything that stands on the globe (gates, castle, trees,
graves, the moon) is cut from the asset sheet by tools/globe_sheet/cut_globe_sheet.gd.
The SVGs are the shipped assets; this script only exists so they can be redrawn consistently.
Run: python tools/make_globe_art.py
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "sprites", "single", "ui", "globe")
TILE_W, TILE_H = 1600, 1240
SWAY = 110.0

GOLD = '<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe7ae"/><stop offset="1" stop-color="#c8913e"/></linearGradient>'
GLOW = '<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffd27a" stop-opacity="0.85"/><stop offset="1" stop-color="#ff8a2a" stop-opacity="0"/></radialGradient>'
INK = "#1e1218"      # outlines
WIN = "#ffd27a"      # lit windows
RIM = "#e0a95a"      # moonlit edge

# Village palette (dusk): plaster, timber, roof tile, straw, stone, leaf.
PLASTER, PLASTER2 = "#c9a37a", "#b8936a"
WOOD, WOOD2 = "#7a4b2a", "#a0673a"
ROOF, ROOF2 = "#9a3b2e", "#7d3326"
STRAW, STRAW2 = "#d9a441", "#b8862e"
STONE, STONE2 = "#9a8d9a", "#7d7280"
LEAF, LEAF2 = "#4f6b3a", "#3d5530"
SLATE = "#5a4a6a"


WRITTEN = set()   # files this run wrote; anything else in OUT is stale and removed at the end


def write(name, w, h, body, defs=""):
    WRITTEN.add(name)
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n')
        if defs:
            f.write(f"<defs>{defs}</defs>\n")
        f.write(body)
        f.write("\n</svg>\n")


def road_x(t):
    return TILE_W / 2 + SWAY * math.sin(2 * math.pi * t / TILE_H)


# --- sky: the globe floats in it ---------------------------------------------------------------
def sky():
    rnd = random.Random(7)
    stars = "".join(f'<circle cx="{rnd.randint(8, 1072)}" cy="{rnd.randint(8, 1910)}" r="{rnd.choice([1.2, 1.6, 2, 2.6])}" opacity="{rnd.choice([0.5, 0.7, 0.9])}"/>' for _ in range(140))
    defs = ('<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#07030d"/>'
            '<stop offset="0.45" stop-color="#170a26"/><stop offset="0.8" stop-color="#2a0f2a"/><stop offset="1" stop-color="#12061a"/></linearGradient>')

    def cloud(x, y, s):
        return (f'<g transform="translate({x} {y}) scale({s})"><path d="M0 40 Q10 10 50 18 Q70 -4 110 12 Q150 0 170 30 Q200 32 200 46 Z" fill="#2a1638" opacity="0.85"/>'
                f'<path d="M50 18 Q70 -4 110 12 Q150 0 170 30" fill="none" stroke="{RIM}" stroke-width="3" opacity="0.5" stroke-linecap="round"/></g>')
    body = (f'<rect width="1080" height="1920" fill="url(#sky)"/><g fill="#f6e7c8">{stars}</g>'
            + cloud(40, 180, 1.3) + cloud(560, 420, 0.9) + cloud(-60, 1500, 1.6) + cloud(700, 1680, 1.2))
    write("sky.svg", 1080, 1920, body, defs)


if __name__ == "__main__":   # the bats and crows are painted by tools/paint_ui/extras.py
    sky()
    print("wrote", OUT)
