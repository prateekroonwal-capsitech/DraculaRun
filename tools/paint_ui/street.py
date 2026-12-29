"""What stands, hangs and lives in the streets of the levels: signs and washing on one picture, the owl, the cat (see brush.py).
tools/make_landmarks.gd cuts the signs out: SPOTS is its table UV, change both together."""
import math
from PIL import Image, ImageChops
import brush as B
from brush import Icon, piece, scaled
from extras import letters
from icons import BONE, BRASS, CRIMSON, GOLD, STONE_D

WOOD, PAPER, BROWN, CLOTH, INKY = (150, 100, 74), (226, 196, 148), (74, 26, 34), (58, 44, 84), (52, 26, 40)
# name: x, y, width, height on the 1024 x 1024 picture
SPOTS = {"poster": (0, 0, 300, 390), "back_soon": (304, 0, 500, 250), "soup": (304, 254, 420, 170), "bread": (304, 428, 420, 210), "garlic": (828, 0, 150, 420),
         "cape": (0, 394, 300, 390), "shirt": (304, 642, 250, 220), "johns": (558, 642, 200, 330), "sheet": (762, 428, 256, 262), "socks": (762, 694, 256, 170),
         "leg": (734, 254, 90, 170), "gap": (762, 864, 262, 160), "cream": (304, 862, 250, 162), "ring_me": (160, 784, 140, 160), "sun_off": (0, 944, 300, 80), "bulbs": (558, 972, 200, 52)}

def word(i, text, cx, y, size, rgb, gap=0.5):
    """A line of type centred on cx, y = baseline."""
    m, w = letters(i, text, 0, y, size, gap); i.flat(ImageChops.offset(m, int((cx - w / 2) * 4), 0), rgb)

def board(w, h, seed, rgb=WOOD):
    """Two planks on two short chains. PAPER: bare light wood, for a sign that hangs in the shade."""
    i = Icon(w, h, seed=seed)
    for x in (w * .16, w * .84):
        for k in range(3): i.fill(ImageChops.subtract(i.ellipse(x, 7 + k * 9, 4.6, 7), i.ellipse(x, 7 + k * 9, 1.8, 3.6)), STONE_D, 2, outline=1.6)
    top = 28; mid = (top + h) / 2
    i.fill(i.poly([(6, top + 4), (w * .4, top), (w - 7, top + 3), (w - 4, mid), (w * .5, mid + 2), (5, mid - 1)], False, 1.5), rgb, 8, outline=3)
    i.fill(i.poly([(4, mid + 1), (w * .6, mid + 3), (w - 6, mid), (w - 8, h - 7), (w * .45, h - 4), (8, h - 8)], False, 1.5), tuple(int(c * .93) for c in rgb), 8, outline=3)
    for y in (top + 16, mid - 14, mid + 18, h - 22): i.flat(i.line([(16, y), (w * .4, y + i.r.uniform(-3, 3)), (w - 18, y + i.r.uniform(-3, 3))], 1.8), BROWN, .35)
    for x in (18, w - 19):
        for y in (top + 14, h - 20): i.fill(i.ellipse(x, y, 4), STONE_D, 2, outline=1.4)
    return i

def bulb(i, x, y, r):
    """A head of garlic."""
    i.fill(i.poly([(x, y - r * 1.5), (x + r * .3, y - r * .8), (x + r, y - r * .1), (x + r * .8, y + r * .75), (x, y + r), (x - r * .8, y + r * .75), (x - r, y - r * .1), (x - r * .3, y - r * .8)]), (236, 220, 214), r * .5, light=.6, dark=.5, outline=2.6)
    for d in (-.42, 0, .42): i.flat(i.line([(x + d * r * .3, y - r * .7), (x + d * r * 1.1, y), (x + d * r * .5, y + r * .8)], 1.8), (150, 96, 130), .75)

def poster():
    """WANTED again, by somebody who can't draw."""
    i = Icon(300, 390, seed=211); RED = (176, 34, 40)
    i.fill(i.poly([(12, 18), (82, 10), (160, 18), (236, 9), (289, 18), (283, 112), (292, 204), (281, 300), (290, 376), (214, 366), (172, 381), (108, 369), (52, 380), (9, 370), (18, 268), (9, 180), (18, 92)], wobble=1.5), PAPER, 9, light=.4, dark=.35, outline=4)
    word(i, "WANTED", 150, 78, 54, INKY)
    def pen(pts, w=6, c=INKY): i.flat(i.line([(x + i.r.uniform(-1.6, 1.6), y + i.r.uniform(-1.6, 1.6)) for x, y in pts], w), c, .95)
    ring = [(150 + math.cos(a / 14 * 6.4) * (56 + (a % 3) * 2), 178 + math.sin(a / 14 * 6.4) * (50 - (a % 2) * 3)) for a in range(16)]
    i.flat(i.poly([(72, 318), (98, 244), (150, 226), (206, 246), (232, 318), (190, 304), (150, 322), (110, 304)]), RED, .8); pen([(72, 318), (98, 244), (150, 226), (206, 246), (232, 318), (190, 304), (150, 322), (110, 304), (72, 318)])
    i.flat(i.poly(ring), (236, 214, 200), .9); pen(ring)
    for s in (-1, 1):
        pen([(150 + s * 50, 158), (150 + s * 78, 118), (150 + s * 58, 188)]); i.flat(i.ellipse(150 + s * 22, 168, 11 + 3 * s, 12), (250, 246, 236)); pen([(150 + s * 22 + 12 * math.cos(a), 168 + 12 * math.sin(a)) for a in [k * .7 for k in range(10)]], 4)
        i.flat(i.ellipse(150 + s * 22 + 3, 171 - s * 3, 4.4), INKY); pen([(150 + s * 92, 262), (150 + s * 128, 226 + s * 14)]); pen([(150 + s * 128, 226 + s * 14), (150 + s * 138, 214 + s * 14)], 4); pen([(150 + s * 128, 226 + s * 14), (150 + s * 140, 230 + s * 14)], 4)
        i.flat(i.poly([(150 + s * 18 - 8, 204), (150 + s * 18 + 8, 204), (150 + s * 18, 226)], False), (250, 246, 236)); pen([(150 + s * 18 - 8, 203), (150 + s * 18, 227), (150 + s * 18 + 8, 203)], 4)
    pen([(112, 200), (132, 207), (150, 203), (170, 208), (190, 199)]); pen([(118, 136), (130, 116), (142, 134), (152, 110), (164, 134), (176, 118), (184, 138)], 7)
    word(i, "LOOKS LIKE THIS", 150, 352, 27, INKY, .2)
    for x in (30, 270): i.fill(i.ellipse(x, 30, 6), STONE_D, 3, outline=2)
    return i.done()

def back_soon():
    i = board(500, 250, 213); word(i, "BACK IN", 250, 124, 64, PAPER); word(i, "300 YEARS", 250, 214, 74, (255, 214, 120)); return i.done()

def soup():
    i = board(420, 170, 217); word(i, "GARLIC", 210, 92, 50, PAPER); word(i, "SOUP", 210, 146, 50, (255, 214, 120)); return i.done()

def bread():
    i = board(420, 210, 223); word(i, "GARLIC", 270, 110, 56, PAPER); word(i, "BREAD", 270, 178, 60, (255, 214, 120))
    i.fill(i.poly([(26, 150), (34, 104), (70, 72), (106, 74), (124, 106), (112, 152), (84, 178), (46, 178)]), (204, 132, 70), 12, light=.7, outline=3)
    for k in range(3): i.flat(i.line([(52 + k * 20, 100 - k * 4), (70 + k * 16, 122 + k * 2)], 5), (250, 206, 140), .9)
    return i.done()

def garlic():
    """A string of garlic, for a door post."""
    i = Icon(150, 420, seed=227); i.fill(i.line([(75, 6), (70, 90), (80, 200), (72, 300), (76, 372)], 7), (170, 142, 86), 3, outline=2.4)
    i.fill(i.poly([(75, 22), (44, 4), (48, 34)]), CRIMSON, 4, outline=2.4); i.fill(i.poly([(75, 22), (106, 4), (102, 34)]), CRIMSON, 4, outline=2.4)
    for k in range(9): bulb(i, 75 + (-1) ** k * (26 - k), 66 + k * 38, 27 - k * .8)
    return i.done()

def pegs(i, xs, y=10):
    for x in xs: i.fill(i.rect(x - 4, y - 8, x + 4, y + 16, 2), BRASS, 2, outline=1.8)

def cape(cloth=CLOTH, trim=CRIMSON, jewel=GOLD, on_line=True):
    """His spare cape, drying between other people's washing; without the pegs it hangs in his wardrobe (wardrobe.py)."""
    i = Icon(300, 390, seed=229)
    i.fill(i.poly([(58, 22), (150, 40), (242, 22), (262, 120), (276, 250), (290, 356), (252, 330), (224, 372), (188, 336), (150, 380), (112, 336), (76, 372), (48, 330), (10, 356), (24, 250), (38, 120)]), trim, 10, outline=4)
    i.fill(i.poly([(70, 26), (150, 46), (230, 26), (246, 120), (256, 240), (264, 334), (244, 316), (222, 356), (188, 320), (150, 364), (112, 320), (78, 356), (56, 316), (36, 334), (44, 240), (54, 120)]), cloth, 16, light=.75, outline=3)
    for pts in ([(150, 60), (146, 190), (152, 350)], [(104, 56), (90, 190), (80, 334)], [(196, 56), (210, 190), (220, 334)]): i.flat(i.line(pts, 4), B.INK, .55)
    for s in (-1, 1): i.fill(i.poly([(150, 52), (150 + s * 40, 40), (150 + s * 104, 8), (150 + s * 96, 62), (150 + s * 60, 88)]), trim, 8, light=.6, outline=3.4)
    i.fill(i.ellipse(150, 60, 11), jewel, 5, outline=2.6)
    if on_line: pegs(i, (66, 234), 18)
    return i.done()

def shirt():
    i = Icon(250, 220, seed=233); i.fill(i.poly([(66, 14), (104, 14), (125, 34), (146, 14), (184, 14), (240, 96), (206, 120), (186, 92), (190, 206), (126, 212), (60, 205), (64, 92), (44, 120), (10, 96)], False, 1), (214, 206, 222), 11, light=.6, dark=.5, outline=3.4)
    i.flat(i.line([(125, 36), (124, 208)], 2.4), B.INK, .5)
    for y in (70, 108, 146): i.fill(i.ellipse(125, y, 4), BRASS, 2, outline=1.4)
    pegs(i, (76, 174)); return i.done()

def johns():
    """Striped long johns."""
    i = Icon(200, 330, seed=239); m = i.poly([(34, 14), (100, 18), (166, 14), (172, 90), (176, 210), (182, 312), (124, 316), (116, 200), (101, 128), (86, 200), (78, 316), (18, 312), (26, 210), (28, 90)], False, 1); i.fill(m, (232, 214, 206), 10, light=.6, outline=3.4)
    for y in range(44, 316, 34): i.flat(ImageChops.multiply(m, i.line([(8, y), (100, y + 5), (192, y)], 14)), (190, 60, 66), .85)
    i.fill(i.rect(76, 24, 124, 84, 3), (232, 214, 206), 4, outline=2.4); i.fill(i.ellipse(84, 34, 3.6), BRASS, 1.5, outline=1.2); i.fill(i.ellipse(116, 34, 3.6), BRASS, 1.5, outline=1.2); pegs(i, (46, 154)); return i.done()

def sheet():
    i = Icon(256, 262, seed=241); i.fill(i.poly([(10, 14), (90, 20), (170, 13), (246, 18), (250, 130), (246, 250), (188, 240), (126, 252), (66, 241), (8, 250), (5, 130)], wobble=1), (232, 212, 184), 14, light=.5, outline=3.4)
    for x in (56, 118, 186): i.flat(i.line([(x, 34), (x + 8, 130), (x - 4, 226)], 4), (150, 112, 122), .4)
    i.fill(i.poly([(156, 150), (200, 146), (204, 192), (160, 196)], False, 1), (176, 96, 92), 4, outline=2.2); pegs(i, (24, 128, 232)); return i.done()   # a patch

def socks():
    i = Icon(256, 170, seed=251)
    for x, c in ((14, (178, 62, 60)), (94, (92, 124, 96)), (174, (178, 62, 60))):
        m = i.poly([(x + 14, 14), (x + 46, 14), (x + 48, 90), (x + 68, 118), (x + 64, 142), (x + 40, 148), (x + 14, 122), (x + 12, 80)]); i.fill(m, c, 7, light=.6, outline=3.2); i.flat(ImageChops.multiply(m, i.line([(x, 34), (x + 70, 35)], 9)), BONE, .85); pegs(i, (x + 30,))
    return i.done()

def leg():
    """One leg upside down: somebody fell into the rain barrel."""
    i = Icon(90, 170, seed=269); m = i.poly([(25, 168), (28, 122), (24, 86), (30, 50), (58, 50), (62, 88), (58, 124), (66, 168)]); i.fill(m, (232, 214, 206), 7, light=.6, outline=3.2)
    for y in range(70, 170, 25): i.flat(ImageChops.multiply(m, i.line([(14, y), (45, y + 5), (76, y)], 12)), (190, 60, 66), .9)
    i.fill(i.poly([(24, 62), (21, 34), (22, 15), (48, 9), (74, 11), (85, 20), (79, 33), (61, 38), (61, 62)]), (104, 66, 60), 8, light=.7, outline=3.2)
    i.fill(i.poly([(18, 16), (20, 5), (50, 3), (78, 5), (86, 14), (60, 13), (40, 14)]), (62, 38, 48), 3, outline=2.4)
    i.fill(i.line([(23, 47), (61, 47)], 7), (62, 38, 48), 2, outline=2); i.fill(i.rect(36, 41, 50, 54, 2), BRASS, 3, outline=2); return i.done()

def gap():
    i = board(262, 160, 271, PAPER); word(i, "MIND", 131, 88, 52, INKY); word(i, "THE GAP", 131, 143, 45, INKY); return i.done()

def cream():
    i = board(250, 162, 277, PAPER); word(i, "SUN CREAM", 125, 84, 32, INKY)
    i.fill(i.poly([(22, 104), (228, 98), (231, 146), (20, 151)], False, 1), CRIMSON, 6, light=.3, outline=3); word(i, "SOLD OUT", 125, 139, 36, (255, 236, 200)); return i.done()

def ring_me():
    """Carved into a gravestone; the arrow shows the bell beside it."""
    i = Icon(140, 160, seed=283)
    for text, y, size in (("PLEASE", 44, 36), ("RING", 102, 52)): m, w = letters(i, text, 0, y, size); i.fill(ImageChops.offset(m, int((70 - w / 2) * 4), 0), BONE, 3, light=.4, outline=3.4)
    i.fill(i.poly([(26, 126), (84, 124), (84, 112), (118, 133), (84, 154), (84, 142), (26, 141)], False, 1), GOLD, 4, outline=3.4); return i.done()

def sun_off():
    i = Icon(300, 80, seed=293); i.fill(i.poly([(6, 14), (150, 9), (294, 13), (296, 44), (293, 70), (150, 74), (7, 69), (4, 42)], False, 1.5), PAPER, 8, outline=3)
    for y in (22, 62): i.flat(i.line([(16, y), (130, y + 2), (284, y - 1)], 1.8), BROWN, .35)
    word(i, "TURN OFF THE SUN", 150, 52, 26, INKY, 0); return i.done()

def bulbs():
    """Four heads of garlic in a row, for the heap in the wagon."""
    i = Icon(200, 52, seed=307)
    for k in range(4): bulb(i, 26 + k * 49.5, 30 - k % 2, 18)
    return i.done()

def signs():
    im = Image.new("RGBA", (1024, 1024))
    for name, (x, y, w, h) in SPOTS.items():
        p = globals()[name](); assert p.size == (w, h), name; im.paste(p, (x, y))
    return im

def owl():
    """Four pictures side by side, 160 x 200 each: looks left, ahead, right, eyes shut."""
    im = Image.new("RGBA", (640, 200)); F, FD, FACE = (124, 92, 104), (84, 58, 78), (232, 204, 168)
    for k, look in enumerate((-1, 0, 1, 0)):
        i = Icon(160, 200, seed=257)
        for x in (64, 96): i.fill(i.poly([(x - 10, 178), (x + 10, 178), (x + 13, 193), (x, 188), (x - 13, 193)]), BRASS, 3, outline=2.4)
        i.fill(i.poly([(80, 62), (118, 76), (134, 116), (126, 160), (104, 184), (80, 188), (56, 184), (34, 160), (26, 116), (42, 76)]), F, 13, light=.7, outline=3.4)
        for y, n in ((112, 3), (132, 4), (152, 3)):
            for j in range(n): i.flat(i.poly([(80 + (j - (n - 1) / 2) * 17 - 6, y), (80 + (j - (n - 1) / 2) * 17, y + 11), (80 + (j - (n - 1) / 2) * 17 + 6, y)]), FACE, .75)
        for s in (-1, 1): i.fill(i.poly([(80 + s * 40, 88), (80 + s * 60, 116), (80 + s * 54, 160), (80 + s * 32, 178), (80 + s * 34, 130)]), FD, 7, light=.8, outline=2.8)
        hx = 80 + look * 9
        i.fill(i.poly([(hx, 18), (hx + 28, 16), (hx + 54, 7), (hx + 52, 36), (hx + 56, 58), (hx + 38, 86), (hx, 94), (hx - 38, 86), (hx - 56, 58), (hx - 52, 36), (hx - 54, 7), (hx - 28, 16)]), F, 10, light=.75, outline=3.4)
        for s in (-1, 1):
            r = 25 - 5 * (s == look); ex = hx + s * 23 + look * 12; i.fill(i.ellipse(ex, 50, r, 26), FACE, 6, light=.5, dark=.4, outline=2)
            if k == 3: i.flat(i.line([(ex - 13, 52), (ex, 58), (ex + 13, 52)], 5), B.INK)
            else: i.fill(i.ellipse(ex, 50, r - 8, 17), (255, 204, 76), 4, light=.6, dark=.3, outline=2.4); i.flat(i.ellipse(ex + look * 5, 50, 8 - 1.5 * (s == look), 10), B.INK); i.flat(i.ellipse(ex + look * 5 - 3, 46, 2.6), (255, 250, 236))
        i.fill(i.poly([(hx + look * 13 - 8, 58), (hx + look * 13 + 8, 58), (hx + look * 16, 78)]), BRASS, 4, outline=2.4); im.paste(i.done(), (k * 160, 0))
    return im

def sat(sit, blink, tail):
    """The sitting cat once more: with its eyes shut, or the tail swung to the side."""
    body, end = sit.copy(), sit.copy(); body.paste((0, 0, 0, 0), (118, 80, 200, 130)); end.paste((0, 0, 0, 0), (0, 0, 112, 130)); end.paste((0, 0, 0, 0), (0, 0, 200, 80)); end.paste((0, 0, 0, 0), (0, 0, 119, 109))   # the tail reaches a little behind the body
    im = Image.alpha_composite(end.rotate(-11 * tail, Image.BICUBIC, center=(119, 119)), body) if tail else sit.copy()
    if blink:
        i = Icon(200, 130, seed=3)
        for x, y, tilt in ((81, 43, 1.5), (102, 39, -1.5)):
            i.flat(i.ellipse(x, y, 8, 7), sit.getpixel((91, 35))[:3]); i.flat(i.line([(x - 6, y - tilt), (x, y + 3), (x + 6, y + tilt - 2)], 2.4), B.INK)
        im = Image.alpha_composite(im, i.done())
    return im

def cat():
    """Fifteen pictures side by side, 200 x 130 each: sits (the menu's cat), one gallop to the right, a walk of six steps to the
    right, and sitting again three times: blinks, the tip of the tail up, further up."""
    im = Image.new("RGBA", (3000, 130)); c = scaled(piece("cat"), 1.06); im.paste(c, (100 - c.width // 2, 128 - c.height)); C, CD = (74, 54, 96), (50, 36, 68)
    def paw(t):   # one foot of the walk at time t (0..1): on the ground it goes back evenly, then it is lifted forward
        t %= 1; return (30 - 60 * t / .62, 0) if t < .62 else (-30 + 60 * (t - .62) / .38, 12 * math.sin(math.pi * (t - .62) / .38))
    def walk(t): return (2 + 1.2 * math.sin(4 * math.pi * t), (paw(t + .75), paw(t + .25)), (paw(t), paw(t + .5)), 3)
    # per picture: height of the back, feet of the front and hind legs (dx, height of the paw), bend of the back
    for k, (lift, front, hind, arch) in enumerate((((4, ((30, 0), (18, 4)), ((-4, 0), (8, 6)), 8)), (10, ((46, 26), (34, 30)), ((-28, 0), (-16, 2)), 0), (16, ((58, 26), (48, 18)), ((-48, 22), (-40, 12)), -6), (8, ((34, 0), (46, 8)), ((-34, 26), (-24, 28)), -2), (4, ((4, 0), (14, 6)), ((12, 8), (24, 14)), 12)) + tuple(walk(t / 6) for t in range(6))):
        i = Icon(200, 130, seed=263); y = 74 - lift
        def leg(x0, y0, dx, up, dark):
            fx, fy = x0 + dx * .8, 122 - up - lift * .3; kx = (x0 + fx) / 2 + (6 if dx < 0 else -5); i.fill(i.line([(x0, y0), (kx, (y0 + fy) / 2 + 2), (fx, fy)], 10), dark, 4, outline=2.4); i.fill(i.ellipse(fx + 4, fy, 7, 4.6), dark, 2, outline=2.2)
        leg(128, y + 10, *front[1], CD); leg(60, y + 8, *hind[1], CD)
        i.fill(i.line([(52, y - 2), (30, y - 14 - arch * .4), (14, y - 10 + arch * .6), (4, y - 24)], 9), C, 4, outline=2.4)                       # tail
        i.fill(i.poly([(44, y - 2), (66, y - 14 - arch * .4), (96, y - 12 - arch), (126, y - 13), (144, y - 4), (142, y + 14), (118, y + 20), (92, y + 14 - arch * .5), (62, y + 20), (46, y + 14)]), C, 9, light=.7, outline=2.8)
        leg(134, y + 10, *front[0], C); leg(56, y + 10, *hind[0], C)
        hx, hy = 158, y - 14
        for ex in (-9, 8): i.fill(i.poly([(hx + ex - 8, hy - 8), (hx + ex - 1, hy - 30), (hx + ex + 8, hy - 8)], False), C, 3, outline=2.6)
        i.fill(i.poly([(hx - 20, hy), (hx - 12, hy - 15), (hx + 6, hy - 17), (hx + 20, hy - 5), (hx + 23, hy + 5), (hx + 10, hy + 13), (hx - 10, hy + 13)]), C, 7, light=.7, outline=2.8)
        i.fill(i.ellipse(hx + 8, hy - 3, 5.4, 6), (255, 214, 70), 2, outline=1.6); i.flat(i.ellipse(hx + 10, hy - 3, 1.8, 4.6), B.INK); i.flat(i.ellipse(hx + 21, hy + 2, 2.4), (200, 120, 140))
        im.paste(i.done(), ((k + 1) * 200, 0))
    for k, (blink, tail) in enumerate(((1, 0), (0, 1), (0, 2))):   # sitting, alive
        sit = im.crop((0, 0, 200, 130)); im.paste(sat(sit, blink, tail), ((12 + k) * 200, 0))
    return im
