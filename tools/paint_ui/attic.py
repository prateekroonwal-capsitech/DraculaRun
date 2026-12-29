"""The Daily Challenge: its notice on the map and the attic the bat flies through, seen from above (see brush.py)."""
from PIL import Image, ImageChops
from brush import INK, Icon, scaled, tint
import icons as I
from extras import flight_bats
from icons import BRASS, GOLD, STONE_D
from wardrobe import nail, paper

CELL = 120   # one cell of DailyBoard on the pictures
PLANKS = ((92, 60, 78), (84, 54, 74), (98, 66, 80), (88, 56, 70))

def plank(seed, rgb):
    """A floor board, one cell wide and three long."""
    w, h = CELL, CELL * 3; i = Icon(w, h, seed=seed); m = i.rect(1, 1, w - 1, h - 1, 3); i.fill(m, rgb, 5, light=.3, dark=.4, outline=0)
    for k in range(5):
        x = 14 + k * 23 + i.r.uniform(-5, 5); i.flat(i.line([(x, 4), (x + i.r.uniform(-6, 6), h * .4), (x + i.r.uniform(-6, 6), h * .7), (x + i.r.uniform(-4, 4), h - 4)], 1.6), INK, .28)
    i.cracks(m, 4, alpha=.35)
    for y in (12, h - 12):
        for x in (22, w - 22): i.fill(i.ellipse(x, y, 3.4), STONE_D, 2, outline=1.2)
    return i.done()

def floor(cols=7, rows=9, wall=30):
    """The boards, a cell's tone each so the eye can count them, and the four beams round them."""
    W, H = cols * CELL, rows * CELL; im = Image.new("RGBA", (W + 2 * wall, H + 2 * wall), INK + (255,))
    boards = [plank(301 + k, c) for k, c in enumerate(PLANKS)]
    for x in range(cols):
        y = -(x * 2 % 3) * CELL; k = x
        while y < H:
            b = boards[k % 4]; b = b.crop((0, max(0, -y), CELL, min(b.height, H - y))); im.alpha_composite(b, (wall + x * CELL, wall + max(0, y))); y += 3 * CELL; k += 3
    dark = Image.new("RGBA", (CELL, CELL), INK + (34,))
    for x in range(cols):
        for y in range(rows):
            if (x + y) % 2: im.alpha_composite(dark, (wall + x * CELL, wall + y * CELL))
    shade = Icon(im.width, wall + 34, seed=311); shade.flat(shade.rect(wall, wall, im.width - wall, wall + 12, 2), INK, .7, 7); im.alpha_composite(shade.done())   # under the top beam
    def beam(w, h, seed):
        i = Icon(w, h, seed=seed); m = i.rect(2, 2, w - 2, h - 2, 6); i.fill(m, (128, 84, 70), 7, light=.5, outline=2.6); i.cracks(m, 14, alpha=.4, size=12); return i.done()
    for (w, h, x, y, s) in ((wall, im.height, 0, 0, 313), (wall, im.height, im.width - wall, 0, 315), (im.width, wall, 0, 0, 317), (im.width, wall, 0, im.height - wall, 319)): im.alpha_composite(beam(w, h, s), (x, y))
    return im

def crate():
    """What stops him: a chest from above, its lid braced crosswise."""
    i = Icon(CELL, seed=321); i.flat(i.rect(8, 12, 118, 118, 10), INK, .6, 4); m = i.rect(6, 4, 112, 110, 8); i.fill(m, (170, 112, 72), 8, light=.6, outline=3.4)
    for x in (40, 76): i.flat(i.line([(x, 8), (x + 1, 106)], 2.2), INK, .5)
    for pts in (((16, 16), (102, 98)), ((102, 16), (16, 98))): i.fill(ImageChops.multiply(i.line(pts, 15), m), (196, 134, 84), 4, light=.6, outline=2)
    for x0, y0, x1, y1 in ((6, 4, 112, 20), (6, 94, 112, 110), (6, 4, 22, 110), (96, 4, 112, 110)): i.fill(i.rect(x0, y0, x1, y1, 5), (142, 92, 62), 4, light=.5, outline=2)
    for x in (14, 104):
        for y in (12, 102): i.fill(i.ellipse(x, y, 4.4), BRASS, 2, light=.8, outline=1.4)
    return i.done()

def sunbeam():
    """What burns him: sunlight through a hole in the roof, the window's cross in it."""
    i = Icon(CELL, seed=331); m = i.rect(9, 9, 111, 111, 9); i.flat(m, (255, 170, 60), .75, 7); i.fill(m, (255, 206, 92), 9, light=.8, dark=.25, outline=0)
    i.flat(i.rect(20, 20, 100, 100, 8), (255, 244, 186), .85, 5)
    for pts in (((60, 10), (60, 110)), ((10, 60), (110, 60))): i.flat(i.line(pts, 9), (196, 104, 44), .8, .8)
    return i.done()

def shutter():
    """A closed shutter: dark slats, light only in the cracks. The cord opens it."""
    i = Icon(CELL, seed=337); i.flat(i.rect(7, 7, 113, 113, 8), (255, 186, 70), .8, 3); m = i.rect(9, 9, 111, 111, 7); i.fill(m, (74, 50, 84), 6, light=.4, outline=2.6)
    for k in range(6): i.fill(ImageChops.multiply(i.poly([(15, 18 + k * 15), (105, 17 + k * 15), (105, 28 + k * 15), (15, 29 + k * 15)], False, .8), m), (108, 76, 108), 3, light=.6, outline=1.8)
    i.fill(i.rect(55, 10, 65, 110, 3), (86, 58, 92), 3, light=.5, outline=1.8); i.flat(i.line([(60, 12), (60, 108)], 1.8), (255, 206, 110), .8, .4)
    return i.done()

def web():
    """A cobweb he sticks to, its spider in a corner."""
    i = Icon(CELL, seed=341); c = (60, 60); ends = [(60, 5), (99, 21), (115, 60), (98, 100), (60, 115), (21, 98), (5, 60), (22, 21)]; S = (226, 220, 240)
    for back, w, rgb, al in ((True, 5.4, INK, .75), (False, 2.6, S, 1)):
        for e in ends: i.flat(i.line([c, e], w), rgb, al)
        for r in (.28, .5, .72, .93):
            p = [(c[0] + (x - c[0]) * r, c[1] + (y - c[1]) * r) for x, y in ends]
            for a, b in zip(p, p[1:] + p[:1]):
                m = ((a[0] + b[0]) / 2 + (c[0] - (a[0] + b[0]) / 2) * .16, (a[1] + b[1]) / 2 + (c[1] - (a[1] + b[1]) / 2) * .16); i.flat(i.line([a, m, b], w * .85), rgb, al)
    for s in (-1, 1):
        for dy in (-7, -2, 3, 8): i.flat(i.line([(88, 84 + dy * .5), (88 + s * 9, 84 + dy * 1.1 - 3), (88 + s * 14, 84 + dy * 1.9)], 2.4), INK)
    i.fill(i.ellipse(88, 87, 8.5, 9.5), (120, 40, 70), 4, light=.7, outline=2); i.fill(i.ellipse(88, 77, 5.4), (92, 34, 62), 2, light=.6, outline=1.8)
    for x in (86, 90.4): i.flat(i.ellipse(x, 76, 1.3), (255, 240, 200))
    return i.done()

def cord():
    """The cord that works all shutters: a red tassel on a brass ring."""
    i = Icon(CELL, seed=347); i.flat(i.ellipse(62, 66, 44), INK, .5, 5)
    i.fill(ImageChops.subtract(i.ellipse(60, 60, 48), i.ellipse(60, 60, 35)), BRASS, 5, light=.8, outline=3)
    i.fill(i.poly([(56, 14), (65, 14), (66, 50), (55, 50)]), (232, 196, 120), 3, outline=2.2); i.fill(i.ellipse(60, 52, 12), GOLD, 5, light=.8, outline=2.6)
    i.fill(i.poly([(49, 58), (71, 58), (80, 98), (72, 104), (66, 100), (60, 106), (54, 100), (47, 104), (40, 97)]), (190, 28, 46), 7, light=.6, outline=3)
    for x in (52, 60, 68): i.flat(i.line([(60 + (x - 60) * .6, 66), (x, 96)], 2), (96, 12, 30), .7)
    return i.done()

def notice():
    """The button on the map: a notice nailed up, the bat over a moon on it."""
    i = paper(176, 200, 283); i.fill(i.ellipse(88, 92, 56), GOLD, 9, light=.6, outline=3.2); b = scaled(flight_bats().crop((320, 0, 480, 128)), 1.02); i.paste(b, 88 - b.width / 2, 92 - b.height / 2)
    for y, x0, x1 in ((166, 36, 140), (182, 52, 124)): i.flat(i.line([(x0, y), ((x0 + x1) / 2, y + 2), (x1, y - 1)], 5), (74, 26, 34), .85)
    nail(i, 88); return i.done()
