"""Icons the globe sheet has no piece for, painted in its style (see brush.py). Each function
returns a finished RGBA image; paint_ui.py writes them to game/assets."""
import math
from PIL import Image, ImageChops
import brush as B
from brush import Icon, piece, scaled

GOLD, BRASS, STONE, STONE_D = (226, 164, 66), (176, 120, 52), (128, 116, 152), (84, 74, 108)
CRIMSON, WINE, NIGHT, BONE = (164, 28, 40), (96, 18, 38), (40, 26, 58), (238, 224, 196)
SKIN, HAIR, CAPE = (196, 188, 206), (34, 24, 42), (46, 34, 62)

def star(cx, cy, r0, r1, n, turn=0.0, uneven=0.0, r=None):
    pts = []
    for i in range(n * 2):
        a = turn + math.pi * i / n; k = r1 if i % 2 == 0 else r0
        if uneven and i % 2 == 0: k *= 1 + r.uniform(-uneven, uneven)
        pts.append((cx + math.sin(a) * k, cy - math.cos(a) * k))
    return pts

def sun_key():
    """The stolen sun key: a sun with a face for its bow, a worn bit."""
    i = Icon(256, seed=3); i.glow(128, 128, 118, (255, 190, 90), 0.5)
    k = Icon(256, seed=3)
    shaft = k.poly([(121, 104), (135, 104), (134, 170), (135, 226), (128, 234), (121, 226), (122, 170)], wobble=0.8)
    bit = k.poly([(132, 176), (166, 172), (168, 190), (156, 191), (156, 200), (170, 201), (168, 219), (132, 216)], smooth=False, wobble=1.5)
    k.fill(k.poly(star(128, 66, 36, 56, 11, 0.1, 0.12, k.r), smooth=False), BRASS, 7)
    k.fill(bit, BRASS, 6); k.fill(shaft, GOLD, 6)
    k.fill(k.rect(116, 112, 140, 124, 4), GOLD, 5); k.fill(k.rect(118, 152, 138, 160, 3), BRASS, 4)
    disc = k.ellipse(128, 66, 34); k.fill(disc, GOLD, 9)
    k.flat(k.poly([(108, 60), (116, 55), (124, 60), (116, 63)]), B.INK, 0.9); k.flat(k.poly([(132, 60), (140, 55), (148, 60), (140, 63)]), B.INK, 0.9)
    k.flat(k.line([(128, 60), (125, 72), (130, 74)], 2.2), B.INK, 0.75); k.flat(k.line([(114, 80), (122, 85), (134, 85), (143, 79)], 2.6), B.INK, 0.85)
    k.cracks(disc, 3, size=5, alpha=0.35); k.cracks(shaft, 5, size=4, alpha=0.4)
    i.im.alpha_composite(k.im.rotate(-38, Image.BICUBIC)); return i.done()

def crypt_lock(open_=False):
    """An iron crypt lock with the gate's gold bat on its plate; open, its ring stands up with one end free."""
    i = Icon(256, seed=5)
    ring = ImageChops.subtract(i.poly([(66, 120), (68, 44), (98, 8), (150, 5), (186, 38), (191, 82)], wobble=1), i.poly([(94, 124), (96, 56), (112, 35), (144, 33), (160, 56), (163, 92)])) if open_ else ImageChops.subtract(i.poly([(66, 120), (68, 62), (98, 24), (150, 20), (186, 54), (192, 118)], wobble=1), i.poly([(94, 124), (96, 72), (112, 50), (144, 48), (160, 72), (164, 124)]))
    i.fill(ring, STONE, 9); i.cracks(ring, 5, size=6)
    body = i.poly([(42, 112), (128, 102), (214, 114), (218, 176), (204, 228), (130, 240), (54, 230), (38, 174)], wobble=2)
    i.fill(body, STONE_D, 14)
    rim = ImageChops.subtract(body, body.filter(B.ImageFilter.GaussianBlur(26)).point(lambda v: 255 if v > 205 else 0)); i.fill(rim, BRASS, 5, outline=1.4)
    i.cracks(body, 7, size=9, alpha=0.45)
    for x, y in ((62, 132), (194, 134), (68, 212), (190, 212)): i.fill(i.ellipse(x, y, 7), GOLD, 4, outline=1.6)
    bat = B.tint(scaled(piece("bat"), 0.86), GOLD, 0.82)
    i.paste(bat, 128 - bat.width / 2, 132)
    i.fill(i.ellipse(128, 190, 13), (18, 10, 22), 4, light=0.1, outline=2); i.flat(i.poly([(122, 194), (134, 194), (139, 222), (117, 222)], False), (18, 10, 22))
    return i.done()

def fangs():
    """Bite mark: two fangs under a curled lip, no emoji mouth."""
    i = Icon(128, seed=7)
    d = i.ellipse(64, 64, 59, 58); i.fill(d, BRASS, 6); i.fill(i.ellipse(64, 64, 51, 50), (44, 14, 30), 9, light=0.25, outline=1.6)
    i.fill(i.poly([(22, 46), (40, 36), (56, 41), (64, 45), (73, 40), (90, 36), (107, 47), (98, 56), (80, 54), (64, 58), (47, 54), (31, 56)], wobble=0.6), CRIMSON, 5, outline=1.8)
    for f in ([(36, 53), (54, 54), (50, 76), (44, 99), (38, 76)], [(75, 54), (93, 53), (90, 77), (83, 96), (79, 76)]): i.fill(i.poly(f), BONE, 5, outline=1.8)
    i.fill(i.poly([(55, 56), (64, 58), (64, 70), (56, 68)], False), BONE, 3, outline=1.4); i.fill(i.poly([(65, 58), (74, 56), (73, 67), (65, 70)], False), BONE, 3, outline=1.4)
    i.flat(i.poly([(44, 93), (48, 102), (44, 109), (40, 102)]), (214, 34, 44)); return i.done()

def order_seal():
    """The Order of the Dawn: its bell on a hammered sun."""
    i = Icon(256, seed=11)
    rays = i.poly(star(128, 128, 82, 120, 14, 0.06, 0.08, i.r), smooth=False); i.fill(rays, BRASS, 9); i.cracks(rays, 9, size=7, alpha=0.4)
    i.fill(i.ellipse(128, 128, 82), GOLD, 9); i.fill(i.ellipse(128, 128, 69), NIGHT, 12, light=0.3, outline=2)
    i.fill(i.ellipse(130, 176, 11), BRASS, 5); i.fill(i.poly([(119, 78), (128, 68), (138, 78), (137, 88), (119, 88)]), BRASS, 4)
    bell = i.poly([(118, 84), (139, 84), (156, 102), (161, 138), (176, 164), (168, 172), (128, 176), (88, 172), (81, 163), (96, 138), (101, 102)], wobble=1); i.fill(bell, GOLD, 13)
    i.flat(ImageChops.multiply(bell, i.line([(84, 158), (128, 164), (174, 157)], 3)), B.INK, 0.6); i.flat(ImageChops.multiply(bell, i.line([(98, 116), (128, 121), (160, 115)], 2.4)), B.INK, 0.5)
    i.cracks(bell, 5, size=8, alpha=0.5); return i.done()

def count(i, ox=0.0, oy=0.0, s=1.0, mood="calm"):
    """The Count's head and shoulders, about 120 wide at s = 1, centred on (ox, oy) = his chin."""
    def P(pts): return i.poly([(ox + x * s, oy + y * s) for x, y in pts])
    def M(pts): return [(-x, y) for x, y in reversed(pts)]
    ink = 1.9 * max(0.6, s)
    back = [(0, 6), (22, -2), (40, -24), (56, -44), (60, -18), (54, 14), (66, 40), (70, 66)]
    i.fill(P(back + M(back[1:])), WINE, 7 * s, outline=ink)                                                  # collar lining
    i.fill(P([(-72, 68), (-60, 34), (-30, 18), (0, 26), (30, 18), (60, 34), (72, 68)]), CAPE, 8 * s, outline=ink)     # shoulders
    i.fill(P([(-13, 14), (0, 24), (13, 14), (18, 34), (0, 60), (-18, 34)]), BONE, 5 * s, outline=ink * .7); i.fill(P([(-15, 24), (0, 30), (15, 23), (15, 38), (0, 32), (-14, 39)]), CRIMSON, 4 * s, outline=ink * .7)
    for e in (-1, 1): i.fill(P([(e * 27, -40), (e * 43, -54), (e * 38, -34), (e * 28, -22)]), SKIN, 4 * s, outline=ink * .8)   # ears
    face = [(0, 4), (14, -2), (25, -18), (30, -42), (28, -66), (16, -78)]
    i.fill(P(face + M(face[1:])), SKIN, 11 * s, outline=ink)
    i.fill(P([(-31, -44), (-33, -70), (-20, -90), (2, -94), (23, -89), (34, -69), (31, -43), (27, -60), (14, -69), (0, -52), (-13, -69), (-26, -60)]), HAIR, 7 * s, light=0.45, outline=ink)  # widow's peak
    eye = (255, 70, 50) if mood != "calm" else (246, 196, 74)
    for e in (-1, 1):
        i.flat(P([(e * 5, -36), (e * 12, -44), (e * 23, -44), (e * 21, -32), (e * 11, -30)]), (70, 48, 86), 0.8)
        i.fill(P([(e * 7, -36), (e * 13, -40), (e * 21, -39), (e * 17, -33), (e * 11, -33)]), eye, 2 * s, outline=ink * .5); i.flat(i.ellipse(ox + e * 14 * s, oy - 36.5 * s, 1.9 * s, 2.8 * s), B.INK)
        i.flat(P([(e * 3, -41), (e * 13, -48), (e * 26, -51), (e * 25, -46), (e * 13, -43), (e * 5, -37)]), HAIR)
    i.flat(i.line([(ox + 1 * s, oy - 34 * s), (ox - 4 * s, oy - 21 * s), (ox + 2 * s, oy - 18 * s)], 1.8 * s), (90, 68, 104), 0.9)
    i.flat(i.line([(ox + x * s, oy + y * s) for x, y in ([(-12, -9), (-3, -11), (6, -10), (14, -14)] if mood == "calm" else [(-12, -8), (-4, -12), (5, -12), (13, -8)])], 2.2 * s), (74, 20, 40))
    for x in (-7, 6): i.fill(P([(x - 2, -11), (x + 2, -11), (x, -4)]), BONE, 1.5 * s, outline=ink * .4)

def disc(i, c, r, rim, face): i.fill(i.ellipse(c, c, r), rim, r * .1); i.fill(i.ellipse(c, c, r * .85), face, r * .22, light=0.3, outline=1.4)

def hide_button(leave=False):
    i = Icon(160, seed=17); disc(i, 80, 76, BRASS, NIGHT)
    b = scaled(piece("barrel"), 1.12)
    if not leave:
        i.paste(b, 80 - b.width / 2, 36)
        for x in (70, 90): i.flat(i.ellipse(x, 50, 7, 5.5), (255, 120, 40), 0.5, 2.5); i.fill(i.ellipse(x, 50, 5.2, 4), (255, 206, 80), 1.5, outline=0.6)
    else:
        i.paste(B.shade(b, (150, 140, 170)), 80 - b.width / 2, 52)
        i.fill(i.poly([(80, 18), (112, 52), (93, 51), (92, 82), (68, 82), (67, 51), (48, 52)], False, 1), GOLD, 6)
    return i.done()

def move_knob():
    i = Icon(128, seed=19); i.fill(i.ellipse(64, 64, 60), STONE_D, 7, alpha=0.95); i.fill(i.ellipse(64, 64, 50), STONE, 14, outline=1.4)
    i.cracks(i.ellipse(64, 64, 48), 6, size=7, alpha=0.35)
    for a in range(4):
        t = a * math.pi / 2; c, s = math.cos(t), math.sin(t)
        i.flat(i.poly([(64 + c * u - s * v, 64 + s * u + c * v) for u, v in ((42, 0), (31, 9), (31, -9))], False), B.INK, 0.7)
    return i.done()

def move_ring():
    i = Icon(256, seed=23); i.flat(i.ellipse(128, 128, 118), (24, 14, 34), 0.34)
    i.fill(ImageChops.subtract(i.ellipse(128, 128, 122), i.ellipse(128, 128, 111)), STONE, 5, alpha=0.85, outline=1.6)
    for a in range(4):
        t = a * math.pi / 2; i.fill(i.ellipse(128 + math.cos(t) * 116.5, 128 + math.sin(t) * 116.5, 9), STONE_D, 4, outline=1.6)
    return i.done()

def sun_knob():
    """What the thumb slides: a house and its shadow on a sunlit street (the shadows follow the thumb)."""
    i = Icon(128, seed=29); i.fill(i.ellipse(64, 64, 60), BRASS, 5); d = i.ellipse(64, 64, 52); i.fill(d, (244, 194, 112), 7, light=0.35, dark=0.35, outline=1.4)
    i.flat(ImageChops.multiply(d, i.poly([(30, 74), (47, 95), (92, 111), (101, 94), (70, 74)], False)), NIGHT, 0.92)                     # its shadow
    i.fill(i.rect(33, 44, 67, 76, 1), BONE, 5, outline=2.0); i.fill(i.poly([(26, 48), (49, 19), (74, 48)], False, 0.8), CRIMSON, 5, outline=2.0)
    i.fill(i.rect(44, 57, 55, 76, 1), NIGHT, 2, outline=1.2); return i.done()

def sun_ring():
    """Slide it: big arrows left and right, small ones up and down. No sun and no clock marks:
    it is not a wheel (players tried to turn it like one), nor a walking pad."""
    i = Icon(256, seed=31); i.flat(i.ellipse(128, 128, 118), (24, 14, 34), 0.42)
    i.fill(ImageChops.subtract(i.ellipse(128, 128, 122), i.ellipse(128, 128, 111)), BRASS, 5, alpha=0.9, outline=1.6)
    for a in range(4):
        t = a * math.pi / 2; c, s = math.cos(t), math.sin(t); side = a % 2 == 0
        i.fill(i.poly([(128 + c * u - s * v, 128 + s * u + c * v) for u, v in (((108, 0), (70, 30), (77, 0), (70, -30)) if side else ((103, 0), (86, 13), (89, 0), (86, -13)))], False), GOLD if side else BRASS, 5 if side else 3, outline=2.0)
    return i.done()

def sun_turn():
    i = Icon(64, seed=37); i.fill(i.poly(star(32, 32, 15, 25, 8, 0.2, 0.05, i.r), smooth=False), BRASS, 4, outline=1.7); i.fill(i.ellipse(32, 32, 14), GOLD, 6, outline=1.4)
    return i.done()

def moon(lit):
    m = scaled(piece("moon"), 118 / 118); im = Image.new("RGBA", (128, 128))
    if not lit: m = B.shade(B.tint(m, (150, 136, 184), 0.7), (150, 140, 178))
    im.alpha_composite(m, ((128 - m.width) // 2, (128 - m.height) // 2)); return im

def _sign(shape, crossed=False):
    """A white sign, one colour with a ragged edge: the game tints it."""
    i = Icon(96, seed=171); m = shape(i)
    if crossed:                                                         # one pull of the brush: thick where it starts, thin where it ends
        m = ImageChops.subtract(m, i.line([(17, 84), (50, 47), (83, 13)], 20)); m = ImageChops.lighter(m, i.poly([(9, 83), (14, 78), (47, 44), (82, 9), (88, 8), (86, 14), (55, 51), (24, 86), (16, 91)], wobble=0.7))
    fine = B.blotches(i.im.size, 11, 29); m = ImageChops.add(m.filter(B.ImageFilter.GaussianBlur(3)), fine.point(lambda v: v * 3 // 10), 1, -38).point(lambda v: max(0, min(255, (v - 104) * 9)))   # ragged edge
    i.flat(ImageChops.multiply(m, B.blotches(i.im.size, 26, 31).point(lambda v: 255 if v > 96 else 206 + v // 2)), (255, 255, 255)); return i.done()

def _sun(i): return ImageChops.lighter(ImageChops.subtract(i.poly(star(48, 48, 27, 45, 9, 0.12, 0.05, i.r), smooth=False), i.ellipse(48, 48, 27)), i.ellipse(48, 48, 21))
def _bat(i):
    b = scaled(piece("bat"), 92 / piece("bat").width); m = Image.new("L", i.im.size); m.paste(b.getchannel("A").resize((b.width * 4, b.height * 4), Image.LANCZOS), (8, 192 - b.height * 2)); return m.point(lambda v: 255 if v > 110 else 0)
def _eye(i): return ImageChops.lighter(ImageChops.subtract(i.poly([(4, 49), (24, 28), (49, 20), (73, 29), (93, 50), (72, 69), (48, 77), (23, 70)], wobble=0.6), i.ellipse(48, 48, 23, 22)), i.ellipse(48, 48, 12.5))
def _flame(i): return ImageChops.subtract(i.poly([(50, 3), (57, 22), (72, 36), (80, 58), (70, 82), (48, 93), (26, 83), (17, 62), (24, 44), (33, 52), (38, 28)], wobble=0.6), i.poly([(49, 52), (58, 66), (58, 78), (48, 85), (38, 78), (39, 66)]))
def _drop(i): return ImageChops.subtract(i.poly([(48, 3), (60, 25), (76, 49), (77, 71), (65, 88), (48, 93), (31, 88), (19, 71), (20, 49), (36, 25)], wobble=0.6), i.poly([(34, 52), (39, 58), (38, 72), (46, 82), (36, 78), (30, 67)], wobble=0.4))
def _barrel(i):
    m = i.poly([(24, 8), (48, 5), (72, 8), (83, 48), (72, 88), (48, 92), (24, 88), (13, 48)], wobble=0.6)
    for cut in (i.line([(8, 25), (48, 29), (88, 25)], 6), i.line([(8, 70), (48, 74), (88, 70)], 6), i.ellipse(36, 47, 7), i.ellipse(60, 47, 7)): m = ImageChops.subtract(m, cut)   # two hoops, his eyes
    return m

def goal_signs():
    """The signs of the three goals per level, white: the game puts them dark on a lit moon, pale on a dim one.
    turns: the sun of the top bar; bat; seen: an eye crossed out; ring: a flame crossed out; drops."""
    return {name: _sign(shape, crossed) for name, shape, crossed in (("turns", _sun, False), ("bat", _bat, False), ("seen", _eye, True), ("ring", _flame, True), ("drops", _drop, False))}

def pause():
    i = Icon(64, seed=41)
    for x in (13, 36): i.fill(i.poly([(x, 9), (x + 15, 10), (x + 14, 54), (x + 1, 55)], False, 0.8), BONE, 5, outline=2.2)
    return i.done()

def finger():
    """The Count's gloved hand, one finger out: a light glove, seen on dark streets and bright walls."""
    i = Icon(128, 160, seed=43); G = (250, 244, 236)
    i.fill(i.poly([(34, 132), (52, 124), (92, 124), (104, 132), (102, 154), (36, 154)]), CRIMSON, 6, outline=4)
    i.fill(i.poly([(38, 128), (30, 104), (16, 84), (22, 74), (36, 82), (38, 74), (38, 20), (46, 9), (55, 20), (56, 64), (70, 60), (76, 68), (88, 64), (94, 74), (104, 74), (110, 90), (106, 114), (98, 130)]), G, 9, outline=4)
    for l in ([(56, 66), (57, 86)], [(75, 70), (75, 88)], [(93, 76), (92, 92)]): i.flat(i.line(l, 2.8), B.INK, 0.8)
    return i.done()

def arrow():
    i = Icon(128, seed=47); i.fill(i.poly([(47, 10), (81, 11), (80, 58), (111, 57), (65, 116), (17, 58), (48, 58)], False, 1), (255, 228, 140), 9, outline=7); return i.done()

def lost_bat():
    b = piece("bat"); im = Icon(128, seed=53); im.glow(64, 64, 58, (255, 196, 110), 0.65)
    b = B.tint(scaled(b, 118 / b.width), (150, 80, 190), 0.28)
    rim = Icon(128, seed=53); a = Image.new("L", rim.im.size); a.paste(b.getchannel("A").resize((b.width * 4, b.height * 4), Image.LANCZOS), (20, int(256 - b.height * 2)))
    im.flat(a.filter(B.ImageFilter.GaussianBlur(7)).point(lambda v: 255 if v > 40 else 0), (246, 190, 96), 0.95); im.im.alpha_composite(b.resize((b.width * 4, b.height * 4), Image.LANCZOS), (20, int(256 - b.height * 2)))
    return im.done()
