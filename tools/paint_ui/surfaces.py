"""Bakes the levels' painted surfaces into small tiling data textures (game/assets/textures/painted/), so a
phone looks a pixel up instead of computing the brushwork (that cost 13-15 of 46 ms on a Snapdragon 720G).
    python tools/paint_ui/surfaces.py        (about a minute; then godot --headless --path . --import)
Channels, not colours, so every material keeps its own palette:
  stones / tiles / thatch / earth: R = tone (0 = first colour, 1 = second), G = light (0.4..1.6), B = ink (0 = ink line)
  noise: R = soft patches (16 cells), G = finer patches (32 cells), B = grit (64 cells)"""
import math, os, sys
from multiprocessing import Pool
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "game", "assets", "textures", "painted")

def h2(x, y):
    a = (x * .1031) % 1; b = (y * .1031) % 1; c = a
    d = a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33); a += d; b += d; c += d
    return ((a + b) * c) % 1

def noise(x, y, per, salt=0.0):
    """Value noise that repeats every `per` cells (px, py)."""
    ix, iy = math.floor(x), math.floor(y); fx, fy = x - ix, y - iy; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    px, py = per; x0, x1, y0, y1 = ix % px + salt, (ix + 1) % px + salt, iy % py, (iy + 1) % py
    return (h2(x0, y0) * (1 - fx) + h2(x1, y0) * fx) * (1 - fy) + (h2(x0, y1) * (1 - fx) + h2(x1, y1) * fx) * fy

def ss(a, b, x): x = min(1, max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x)
def enc(t, l, i): return (int(min(1, max(0, t)) * 255 + .5), int(min(1, max(0, (l - .4) / 1.2)) * 255 + .5), int(min(1, max(0, i)) * 255 + .5))

COLS, ROWS, CW, CH = 8, 12, .82, .56      # one stones tile = 8 x 12 stones of 0.82 x 0.56 m
def stones(size, y):
    row_out = []; un = .42; joint = .035; W, H = COLS * CW, ROWS * CH; aa = W / size * .9
    for px in range(size):
        x, yy = (px + .5) / size * W, (1 - (y + .5) / size) * H          # image top = towards the light
        slow = noise(x / W * 5, yy / H * 5, (5, 5)); grit = noise(x / W * 46, yy / H * 47, (46, 47), 7)
        u, v = (x + (slow - .5) * .22) / CW, (yy + (slow - .5) * .22) / CH
        r = math.floor(v); a = (h2(r % ROWS, 3.7) - .5) * un; b = 1 + (h2((r + 1) % ROWS, 3.7) - .5) * un; f = v - r
        if f < a: r -= 1; f += 1; b = 1 + a; a = (h2(r % ROWS, 3.7) - .5) * un
        elif f > b: r += 1; f -= 1; a = b - 1; b = 1 + (h2((r + 1) % ROWS, 3.7) - .5) * un
        rr = r % ROWS; u += h2(rr, 9.1) * 7; c = math.floor(u); g = u - c; e = un * 1.5
        l = (h2(c % COLS, rr + 40) - .5) * e; m = 1 + (h2((c + 1) % COLS, rr + 40) - .5) * e
        if g < l: c -= 1; g += 1; m = 1 + l; l = (h2(c % COLS, rr + 40) - .5) * e
        elif g > m: c += 1; g -= 1; l = m - 1; m = 1 + (h2((c + 1) % COLS, rr + 40) - .5) * e
        L, R, D, U = (g - l) * CW, (m - g) * CW, (f - a) * CH, (b - f) * CH; ex, ey = min(L, R), min(D, U); rad = .157
        d = rad - math.hypot(max(0, rad - ex), max(0, rad - ey)) + (grit - .5) * joint * .7
        t = math.floor(h2(c % COLS + 31, rr + 31) * 4) / 3; li = .87 if grit * .6 + slow * .4 > .6 else 1.0; band = joint * 1.5 + .015
        lit = 1 - ss(band - aa, band + aa, min(L, U) - joint + (grit - .5) * band); dim = 1 - ss(band - aa, band + aa, min(R, D) - joint + (grit - .5) * band)
        li *= 1 - .38 * dim; li *= 1 + .4 * lit * (1 - dim); row_out.append(enc(t, li, ss(joint - aa, joint + aa, d)))
    return row_out

def tiles(size, y):      # 8 x 8 rounded roof tiles
    out = []; n = 8
    for px in range(size):
        u, v = (px + .5) / size * n, (1 - (y + .5) / size) * n; soft = noise(u / 8 * 5, v / 8 * 5, (5, 5), 3); v += (soft - .5) * .5
        r = math.floor(v); fv = v - r; rr = r % n; u += (rr % 2) * .5 + (h2(rr, 5) - .5) * .3; c = math.floor(u); fu = u - c
        lip = .1 + .55 * abs((fu - .5) * 2) ** 3 * .45; ink = max(1 - ss(lip, lip + .07, fv), 1 - ss(.03, .07, min(fu, 1 - fu)))
        li = (.82 if soft > .58 else 1) * (1 + .5 * (1 - ss(lip + .2, lip + .24, fv)) - .32 * (fv > .8)); out.append(enc(math.floor(h2(c % n, rr + 11) * 4) / 3, li, 1 - ink * .92))
    return out

def thatch(size, y):     # tiers of straw: 4 tiers, 40 straws across
    out = []
    for px in range(size):
        u, v = (px + .5) / size, 1 - (y + .5) / size; straw = noise(u * 48, v * 3, (48, 3), 5); soft = noise(u * 5, v * 5, (5, 5), 9); fv = (v * 4 + (soft - .5) * .5) % 1
        t = 1 - ((straw > .34) * .55 + (straw > .62) * .45); out.append(enc(t, (1 if soft > .45 else .8) * (.55 + .45 * ss(.03, .12, fv + (straw - .5) * .24)), .25 + .75 * ss(.03, .1, fv + (straw - .5) * .24)))
    return out

def earth(size, y):      # 10 m of trodden earth with pebbles
    out = []; M = 10.0; cells = 16; cs = M / cells
    for px in range(size):
        x, yy = (px + .5) / size * M, (1 - (y + .5) / size) * M; big = noise(x / M * 4, yy / M * 4, (4, 4), 2) * .62 + noise(x / M * 11, yy / M * 11, (11, 11), 4) * .38; mid = noise(x / M * 11, yy / M * 11, (11, 11), 4); grain = noise(x / M * 60, yy / M * 60, (60, 60), 6)
        t = .65 if big + (grain - .5) * .12 < .42 else 0; li = 1 + .1 * (mid > .62) - .1 * (grain < .3); ink = 1.0
        cx, cy = math.floor(x / cs), math.floor(yy / cs); kx, ky = cx % cells, cy % cells; q = h2(kx + 3, ky + 3)
        if q > .7:
            ox = x - (cx + .5 + (h2(kx + 11, ky + 11) - .5) * .5) * cs; oy = yy - (cy + .5 + (q - .85) * 1.6 * .5) * cs; rad = (.07 + .11 * (q * 7 % 1)) * cs; d = math.hypot(ox, oy * 1.35) - rad
            if d < .022: ink = 0.0
            if d < 0: ink = 1.0; t = 1.0; li = 1.45 if oy - ox * .6 > rad * .1 else .95
        out.append(enc(t, li, ink))
    return out

def grain(size, y):
    return [tuple(int(noise((p + .5) / size * n, (y + .5) / size * n, (n, n), s) * 255 + .5) for n, s in ((16, 1), (32, 13), (64, 29))) for p in range(size)]

JOBS = {"stones": (stones, 1024), "tiles": (tiles, 512), "thatch": (thatch, 512), "earth": (earth, 1024), "noise": (grain, 512)}

def line(a): f, n, y = a; return f(n, y)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool() as pool:
        for name, (f, n) in JOBS.items():
            if len(sys.argv) > 1 and name not in sys.argv[1:]: continue
            im = Image.new("RGB", (n, n)); im.putdata([p for r in pool.imap(line, [(f, n, y) for y in range(n)], 16) for p in r]); im.save(os.path.join(OUT, name + ".png"), optimize=True); print(name)
