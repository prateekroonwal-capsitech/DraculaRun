"""Writes the static art for the globe menu map (Home): night sky, bats and crows. The ground
(grass and road) is built from painted textures by tools/globe_sheet/build_ground.gd. Everything that stands on the globe (gates, castle, trees,
graves, the moon) is cut from the asset sheet by tools/globe_sheet/cut_globe_sheet.gd.
The SVGs are the shipped assets; this script only exists so they can be redrawn consistently.
Run: python tools/make_globe_art.py
"""
import math
import re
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


FLAP_FRAMES = 8   # wing poses per flap (SkyLife plays them in a loop)


def tween_path(up, down, t):
    """The same path with every number blended from `up` (t=0) to `down` (t=1); both paths
    must use the same commands in the same order."""
    a, b = re.split(r"(-?\d+\.?\d*)", up), re.split(r"(-?\d+\.?\d*)", down)
    assert len(a) == len(b), "wing paths must have the same shape"
    return "".join(f"{float(x) + (float(y) - float(x)) * t:.1f}" if i % 2 else x for i, (x, y) in enumerate(zip(a, b)))


def flap(name, w, h, wings_up, wings_down, body, wing_style):
    # Frame k is one step round the flap: up, down and back up, eased like a real wingbeat.
    for k in range(FLAP_FRAMES):
        t = (1 - math.cos(2 * math.pi * k / FLAP_FRAMES)) / 2
        write(f"{name}_{k}.svg", w, h, f'<path d="{tween_path(wings_up, wings_down, t)}" {wing_style}/>' + body)


# --- animals: FLAP_FRAMES wing poses each (SkyLife.gd plays them) ---------------------------------
def animals():
    bat_body = f'<ellipse cx="50" cy="44" rx="9" ry="13" fill="#1d1028" stroke="{RIM}" stroke-width="1.5"/><path d="M44 34 L46 26 L50 32 L54 26 L56 34 Z" fill="#1d1028"/><circle cx="47" cy="40" r="1.8" fill="#ff4a3a"/><circle cx="53" cy="40" r="1.8" fill="#ff4a3a"/>'
    flap("bat", 100, 80,
         "M44 42 Q30 14 4 10 Q14 22 10 34 Q22 30 28 40 Q36 34 44 46 Z M56 42 Q70 14 96 10 Q86 22 90 34 Q78 30 72 40 Q64 34 56 46 Z",
         "M44 44 Q30 52 6 70 Q22 66 24 58 Q32 62 36 54 Q40 58 46 50 Z M56 44 Q70 52 94 70 Q78 66 76 58 Q68 62 64 54 Q60 58 54 50 Z",
         bat_body, f'fill="#1d1028" stroke="{RIM}" stroke-width="1.5" stroke-linejoin="round"')
    crow_body = '<path d="M30 40 Q44 30 62 34 L76 30 L70 38 Q66 46 50 46 Q36 48 22 50 Z" fill="#0e0a12"/><circle cx="64" cy="35" r="1.6" fill="#e0a95a"/>'
    flap("crow", 100, 70,
         "M40 38 Q36 12 18 4 Q30 20 26 30 Q34 30 40 38 Z M50 38 Q56 14 76 8 Q62 22 64 32 Q56 32 50 38 Z",
         "M40 42 Q34 56 18 66 Q32 58 34 52 Q38 52 44 44 Z M52 42 Q58 58 74 66 Q62 56 60 50 Q56 50 50 44 Z",
         crow_body, 'fill="#0e0a12"')

if __name__ == "__main__":
    sky()
    animals()
    # Remove art this script no longer writes (and its .import). Rewritten files keep their
    # .import, so Godot keeps their uid and nothing that references them changes.
    for f in os.listdir(OUT):
        if f.removesuffix(".import") not in WRITTEN:
            os.remove(os.path.join(OUT, f))
    print("wrote", OUT)
