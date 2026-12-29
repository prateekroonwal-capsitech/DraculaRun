"""Logo, menu bats and crows, the portrait's moods and the Wanted poster (see brush.py)."""
import math, os
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
import brush as B
from brush import INK, Icon, piece, scaled, tint
from icons import BONE, BRASS, CAPE, CRIMSON, GOLD, HAIR, STONE, STONE_D, WINE, count, crypt_lock, star
from scenes import low_sun

PLAY = os.path.join(B.ROOT, "game", "assets", "sprites", "single", "ui", "globe_art", "play.png")
FONT = os.path.join(B.ROOT, "game", "assets", "fonts", "Skranji-Bold.ttf")

def letters(i, text, x, y, size, gap=0.0):
    """Mask of a line of type (icon units, y = baseline), letters a little uneven as if cut by hand."""
    f = ImageFont.truetype(FONT, int(size * 4)); m = Image.new("L", i.im.size); cx = x * 4
    for ch in text:
        w = f.getlength(ch); one = Image.new("L", (int(w) + 80, int(size * 8))); ImageDraw.Draw(one).text((40, size * 4), ch, font=f, fill=255)
        one = one.rotate(i.r.uniform(-1.6, 1.6), Image.BICUBIC); bb = f.getbbox("H"); m.paste(255, (int(cx - 40), int(y * 4 - size * 4 - bb[3] + i.r.uniform(-1, 1) * size * .06)), one); cx += w + gap * 4
    return m, (cx - x * 4) / 4

def logo():
    """COUNT SHADOW: the letters stand in front of his sun and throw their shadow towards us."""
    i = Icon(840, 280, seed=101)
    s = low_sun(236); i.glow(150, 134, 150, (255, 150, 60), .55); i.paste(s, 150 - s.width / 2, 12); count(i, 150, 196, 1.12)
    fade = Image.new("L", i.im.size, 255); ImageDraw.Draw(fade).rectangle([0, 262 * 4, i.im.width, i.im.height], fill=0); i.im.putalpha(ImageChops.multiply(i.im.getchannel("A"), fade.filter(ImageFilter.GaussianBlur(14))))
    b, w = letters(i, "SHADOW", 262, 204, 111, 2.0); a, _ = letters(i, "COUNT", 274, 98, 63, 11.0)
    top, h = 204 * 4, 60 * 4                                                       # shadow: the big word, laid down and swept away from the sun
    word = b.crop((0, top - 100 * 4, b.width, top)).transpose(Image.FLIP_TOP_BOTTOM).resize((b.width, h)); lean = 0.55
    word = word.transform(word.size, Image.AFFINE, (1, -lean, 0, 0, 1, 0), Image.BILINEAR); m = Image.new("L", i.im.size); m.paste(word, (0, top + 6))
    ramp = Image.new("L", (1, h)); ramp.putdata([int(235 * (1 - y / h) ** .7) for y in range(h)]); r = Image.new("L", i.im.size); r.paste(ramp.resize((i.im.width, h)), (0, top + 6)); i.flat(ImageChops.multiply(m, r), (92, 44, 122), 1.0, 0.7)
    i.fill(a, BONE, 6, outline=5); i.fill(b, GOLD, 10, light=0.75, dark=0.75, outline=7); i.cracks(b, 16, size=9, alpha=0.4)
    bat = scaled(piece("bat"), .62); i.paste(tint(bat, (170, 110, 214), .45), 640, 44)
    return i.done()

def play_button():
    """The owner's Play button with the word in the game's own letters: the red on either side is drawn over the old one."""
    im = Image.open(PLAY).convert("RGBA"); px = im.load(); l, r = 86, 247
    for y in range(17, 80):
        left, right = ([px[x, y][:3] for x in xs] for xs in (range(l - 22, l), range(r, r + 22))); a, b = ([sum(c) / 22 for c in zip(*side)] for side in (left, right))
        for x in range(l, r):
            k = (x - l) / (r - l); n = (x - l) % 44; n = min(n, 43 - n); grain = [(v - m) * (1 - k) + (w - o) * k for v, m, w, o in zip(left[21 - n], a, right[n], b)]
            px[x, y] = tuple(max(0, min(255, int(p + (q - p) * k + g))) for p, q, g in zip(a, b, grain)) + (255,)
    soft = Image.new("L", im.size); ImageDraw.Draw(soft).rectangle([l + 6, 20, r - 7, 76], fill=255); im = Image.composite(im, Image.open(PLAY).convert("RGBA"), soft.filter(ImageFilter.GaussianBlur(3)))
    i = Icon(im.width, im.height, seed=131); i.paste(im, 0, 0); m, w = letters(i, "PLAY", 0, 71, 58, 2.0)
    i.fill(ImageChops.offset(m, int((im.width - w) * 2), 0), (255, 226, 170), 5, light=.6, dark=.5, outline=3.4); return i.done()

def boot_splash(name):
    """The first picture at launch: the loading screen (LoadingScreen.tscn, going to the menu) without its
    text and bar, the logo at the same place and size, so the loading screen takes over without a jump."""
    im = Image.new("RGB", (1080, 1920), (18, 10, 23)); n = name.resize((960, 320), Image.LANCZOS); im.paste(n, (60, 684), n)
    return im

def menu_bats():
    """Eight frames of one wingbeat: the sheet's bat with its wings swung, not a new drawing per frame."""
    src = piece("bat"); W, H = 200, 160; out = []; cx = src.width / 2; body = 13
    for k in range(8):
        t = math.sin(k / 8 * 2 * math.pi + math.pi / 2); up = t * 0.85 + 0.05; im = Image.new("RGBA", (W, H)); k2 = 1.42                      # 1 = wings high, -1 = low
        reach = math.cos(up * 0.75)
        for x in range(W * 2):
            d = (x / 2 - W / 2) / k2; ad = abs(d); s = ad if ad < body else body + (ad - body) / max(.45, reach)
            sx = cx + math.copysign(s, d)
            if not 0 <= sx < src.width - 1: continue
            lift = -(max(0.0, ad - body) ** 1.15) * math.sin(up * 0.75) * 0.72 + (3.0 * t)
            if x % 2 == 0: col = src.crop((int(sx), 0, int(sx) + 1, src.height)).resize((1, int(src.height * k2)), Image.LANCZOS); im.alpha_composite(col, (x // 2, max(0, min(H - col.height, int(H / 2 - col.height / 2 + lift * k2)))))
        out.append(tint(im, (186, 128, 232), 0.42))
    return out

def flight_bats():
    """The bats he turns into, 8 frames in a 4 x 2 sheet: the menu's bats with the gold edge of the lost bat."""
    W, H = 160, 128; sheet = Image.new("RGBA", (W * 4, H * 2))
    for k, b in enumerate(menu_bats()):
        b = b.crop((14, 16, 186, 153)).resize((W - 12, H - 10), Image.LANCZOS); a = Image.new("L", (W, H)); a.paste(b.getchannel("A"), (6, 5))
        rim = a.point(lambda v: 255 if v > 60 else 0).filter(ImageFilter.GaussianBlur(3.6)).point(lambda v: min(255, max(0, (v - 14) * 7)))
        cell = Image.new("RGBA", (W, H), (246, 190, 96, 0)); cell.putalpha(rim); cell.alpha_composite(tint(b, (150, 80, 200), .45), (6, 5)); sheet.paste(cell, (k % 4 * W, k // 4 * H))
    return sheet

def menu_crows():
    out = []; F, FD = (84, 72, 116), (56, 46, 84)
    for k in range(8):
        i = Icon(200, 156, seed=107); up = math.sin(k / 8 * 2 * math.pi + math.pi / 2); y0 = 74 - 5 * up
        def wing(sx, dark, back):
            tip = -58 * up; pts = [(96 + sx, y0 - 6), (118 + sx, y0 - 4), (104 + sx - back, y0 + tip * .62), (78 + sx - back * 1.5, y0 + tip), (60 + sx - back * 1.4, y0 + tip * .93 + 7), (62 + sx - back, y0 + tip * .7 + 8), (48 + sx - back, y0 + tip * .58 + 11), (58 + sx - back * .7, y0 + tip * .36 + 9), (52 + sx, y0 + tip * .14 + 9), (74 + sx, y0 + 5)]
            i.fill(i.poly(pts), dark, 5, light=.8, outline=2)
        wing(16, FD, 6)
        i.fill(i.poly([(20, y0 + 3), (30, y0 + 1), (58, y0 - 3), (60, y0 + 9), (32, y0 + 13), (16, y0 + 15), (24, y0 + 8)]), FD, 4, outline=2)      # tail
        i.fill(i.poly([(52, y0), (84, y0 - 12), (122, y0 - 12), (142, y0 - 15), (154, y0 - 9), (152, y0 + 2), (134, y0 + 8), (106, y0 + 16), (74, y0 + 13)]), F, 8, light=.8, outline=2)
        i.fill(i.poly([(151, y0 - 10), (166, y0 - 5), (180, y0 + 1), (164, y0 + 2), (150, y0 + 1)]), BRASS, 3, outline=2); i.fill(i.ellipse(143, y0 - 6, 3.4), (255, 206, 84), 1, outline=1)
        wing(0, F, 0); out.append(i.done())
    return out

def crow_sitting():
    """The same crow on its feet, for the streets of the levels."""
    i = Icon(200, 156, seed=107); F, FD = (84, 72, 116), (56, 46, 84)
    for x in (88, 102): i.fill(i.line([(x, 112), (x + 3, 138), (x + 14, 141)], 5), BRASS, 2, outline=1.8)
    i.fill(i.poly([(70, 92), (46, 118), (24, 138), (36, 140), (62, 130), (82, 114)]), FD, 4, outline=2)                                       # tail
    i.fill(i.poly([(66, 112), (66, 86), (82, 62), (100, 46), (108, 32), (124, 27), (138, 35), (139, 50), (133, 70), (130, 92), (114, 116), (88, 122)]), F, 8, light=.8, outline=2)
    i.fill(i.poly([(137, 34), (152, 41), (164, 50), (150, 51), (136, 50)]), BRASS, 3, outline=2); i.fill(i.ellipse(127, 40, 3.8), (255, 206, 84), 1, outline=1)
    i.fill(i.poly([(98, 66), (112, 78), (110, 98), (92, 114), (62, 126), (48, 128), (62, 110), (74, 86)]), FD, 5, light=.8, outline=2); return i.done()

def stick_glow():
    """What lights up round the sun stick's handle while a thumb holds it: uneven rays, brushed."""
    i = Icon(256, seed=149); i.glow(128, 128, 122, (255, 156, 56), .8)
    for k in range(16):
        a = k / 16 * 2 * math.pi + i.r.uniform(-.07, .07); far = i.r.uniform(98, 122); w = i.r.uniform(.055, .1)
        i.flat(i.poly([(128 + math.cos(a - w) * 66, 128 + math.sin(a - w) * 66), (128 + math.cos(a) * far, 128 + math.sin(a) * far), (128 + math.cos(a + w) * 66, 128 + math.sin(a + w) * 66)], smooth=False), (255, 222, 136), .85, 1.2)
    return i.done()

def dizzy_star():
    """One of the stars that circle over a bitten guard's head."""
    i = Icon(96, seed=151); i.fill(i.poly(star(48, 48, 18, 41, 5, .12, .06, i.r), False), GOLD, 7, light=.8, outline=3.4); return i.done()

def blood_drop():
    """A drop of blood to collect (level, top bar, win panel, map): a soft light behind it lifts it out of the shade."""
    i = Icon(128, seed=163); i.glow(64, 70, 56, (255, 150, 128), .62)
    body = i.poly([(65, 13), (72, 33), (86, 54), (95, 77), (89, 99), (64, 112), (39, 99), (33, 77), (42, 54), (57, 33)], wobble=.6)
    i.fill(body, (188, 26, 42), 13, light=.75, dark=.7, outline=4.2)
    i.flat(i.poly([(46, 74), (51, 62), (57, 58), (55, 72), (52, 88)]), (255, 214, 204), .92); i.flat(i.ellipse(53, 95, 3.4, 4), (255, 214, 204), .8)
    return i.done()

def hide_eyes():
    """His eyes, looking out of the hay."""
    i = Icon(192, 96, seed=157); i.flat(i.ellipse(96, 50, 84, 34), (22, 12, 32), .82, 7)
    for s in (-1, 1):
        eye = i.poly([(96 + s * x, y) for x, y in ((14, 54), (30, 40), (52, 32), (74, 34), (64, 52), (46, 62), (26, 63))]); i.fill(eye, (255, 208, 84), 4, light=.7, dark=.4, outline=2.6)
        i.flat(i.ellipse(96 + s * 46, 48, 5, 13), (52, 14, 26))
    return i.done()

def portrait(mood):
    """The HUD portrait: calm, singed (sweat, smoke, red eyes), burning (flames, soot)."""
    i = Icon(140, seed=13); inside = i.ellipse(70, 70, 57); hot = mood == "burning"
    i.fill(inside, (240, 120, 36) if hot else (176, 60, 40) if mood == "singed" else WINE, 14, light=0.35, outline=0)
    k = Icon(140, seed=13)
    if hot:
        for c, q in (((226, 72, 26), 1.0), ((255, 164, 48), .72)):
            k.fill(k.poly([(70 + (x - 70) * (.86 + .14 * q), 74 + (y - 74) * q) for x, y in ((26, 92), (20, 60), (31, 68), (34, 30), (46, 46), (56, 8), (68, 32), (82, 4), (90, 38), (105, 24), (106, 60), (121, 54), (114, 92))]), c, 6, outline=2 if q == 1 else 0)
    count(k, 70, 88, 0.83, "calm" if mood == "calm" else mood)
    if mood != "calm":                                                             # the sun on his skin
        w = Image.new("RGB", k.im.size, (255, 122, 46) if hot else (236, 120, 92)); a = k.im.getchannel("A"); k.im = Image.blend(k.im.convert("RGB"), w, .42 if hot else .2).convert("RGBA"); k.im.putalpha(a)
    if hot:                                                                        # his hair is alight
        for c, q in (((222, 58, 22), 1.0), ((255, 186, 62), .62)): k.fill(k.poly([(70 + (x - 70) * q, 44 + (y - 44) * q) for x, y in ((40, 44), (36, 22), (46, 28), (50, 6), (60, 22), (71, 0), (80, 22), (92, 6), (94, 28), (105, 20), (101, 44), (70, 34))]), c, 5, outline=2 if q == 1 else 0)
    if mood == "singed":
        for x, y, q in ((34, 12, .17), (74, 5, .2)): k.paste(tint(scaled(piece("cloud_a"), q), (196, 184, 200), .7), x, y)
        for x, y in ((97, 50), (44, 62)): k.fill(k.poly([(x, y - 6), (x + 3.4, y + 1), (x, y + 4), (x - 3.4, y + 1)]), (170, 214, 240), 2, outline=1.2)
    if hot:
        for x, y, r in ((56, 76, 5), (86, 66, 4), (78, 84, 4), (54, 58, 3)): k.flat(k.ellipse(x, y, r, r * .8), (60, 44, 58), .7, 1)
        for x, y in ((40, 104), (100, 102), (58, 116), (88, 118), (47, 92)): k.flat(k.ellipse(x, y, 4), (255, 130, 40), .9, 1.4); k.flat(k.ellipse(x, y, 1.8), (255, 232, 140))
    k.im.putalpha(ImageChops.multiply(k.im.getchannel("A"), inside)); i.im.alpha_composite(k.im)
    i.fill(ImageChops.subtract(i.ellipse(70, 70, 60), i.ellipse(70, 70, 54.5)), GOLD, 3, outline=1.4); return i.done()

def poster():
    """WANTED: the Order's likeness of him, nailed to walls."""
    i = Icon(192, 256, seed=109); P = (226, 196, 148)
    i.fill(i.poly([(8, 12), (52, 7), (104, 12), (150, 6), (185, 12), (181, 74), (187, 134), (180, 198), (186, 246), (138, 240), (112, 250), (70, 242), (34, 250), (6, 243), (12, 176), (6, 118), (12, 60)], wobble=1), P, 7, light=.4, dark=.35, outline=2.4)
    m, w = letters(i, "WANTED", 0, 52, 34, 0.5); i.flat(ImageChops.offset(m, int((96 - w / 2) * 4), 0), (86, 24, 30)); i.flat(i.line([(24, 62), (168, 61)], 2.4), (86, 24, 30), .9)
    k = Icon(192, 256, seed=109); count(k, 96, 148, 0.84); g = k.im.convert("L").point(lambda v: v * 3 // 4); ink = Image.merge("RGB", [g.point(lambda v, a=a, b=b: a + (b - a) * v // 190 if v < 190 else b) for a, b in zip((52, 26, 34), P)]).convert("RGBA"); ink.putalpha(k.im.getchannel("A")); i.im.alpha_composite(ink)
    i.flat(i.line([(24, 210), (168, 211)], 2.4), (86, 24, 30), .9); m, w = letters(i, "FOR THEFT OF THE SUN", 0, 229, 12.5, .2); i.flat(ImageChops.offset(m, int((96 - w / 2) * 4), 0), (86, 24, 30))
    for x in (28, 164): i.fill(i.ellipse(x, 20, 4.2), STONE_D, 2, outline=1.4)
    return i.done()

def gear():
    """Settings: a brass cog on the same parchment coin as the sound button."""
    i = Icon(160, seed=127); i.fill(i.ellipse(80, 80, 75), (92, 54, 44), 7, outline=3); i.fill(i.ellipse(80, 80, 65), (230, 180, 128), 10, light=.4, dark=.35, outline=1.6)
    pts = [(80 + math.sin(a) * r, 80 - math.cos(a) * r) for k in range(8) for a, r in ((k * math.pi / 4 - .24, 33), (k * math.pi / 4 - .15, 46), (k * math.pi / 4 + .15, 46), (k * math.pi / 4 + .24, 33))]
    i.fill(ImageChops.subtract(i.poly(pts, False, .5), i.ellipse(80, 80, 14)), (74, 34, 40), 5, outline=2.4); return i.done()

def frame(w, h):
    """Gold picture frame for the loading screen's level picture, open in the middle."""
    i = Icon(w, h, seed=113); ring = ImageChops.subtract(i.rect(6, 6, w - 6, h - 6, 5), i.rect(20, 20, w - 20, h - 20, 3)); i.fill(ring, BRASS, 5, outline=3)
    for x in (13, w - 13):
        for y in (13, h - 13): i.fill(i.poly([(x, y - 13), (x + 13, y), (x, y + 13), (x - 13, y)], False), GOLD, 5, outline=2.6)
    return i.done()

def _chain(i, a, b, sag):
    """Iron links from a to b, seen in turn from the front and from the side."""
    n = round(math.dist(a, b) / 11)
    at = lambda t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + sag * 4 * t * (1 - t))
    for k in list(range(1, n, 2)) + list(range(0, n, 2)):
        (x0, y0), (x1, y1) = at(k / n), at((k + 1) / n); turn = math.atan2(y1 - y0, x1 - x0); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        oval = lambda rx, ry: i.poly([(cx + math.cos(turn) * rx * math.cos(u) - math.sin(turn) * ry * math.sin(u), cy + math.sin(turn) * rx * math.cos(u) + math.cos(turn) * ry * math.sin(u))
                                      for u in (j * math.pi / 5 for j in range(10))])
        i.fill(ImageChops.subtract(oval(9.5, 6.6), oval(5, 2.6)) if k % 2 == 0 else oval(8, 2.8), STONE, 3, light=.8, outline=1.8)

def gates():
    """The map's gate (globe_sheet cut it) three more times: its candles out, chained up in the dark, and the chain alone, which falls off."""
    lit = Image.open(os.path.join(B.ROOT, "game", "assets", "sprites", "single", "ui", "globe_art", "gate.png")).convert("RGBA")
    out = lit.copy(); wicks = Icon(lit.width, lit.height, seed=3)
    for x in (29, 161):
        out.paste((0, 0, 0, 0), (x - 8, 88, x + 8, 113)); wicks.flat(wicks.line([(x, 107), (x + 1, 116)], 2.4), INK)
        out.paste(B.shade(out.crop((x - 12, 113, x + 12, 137)), (188, 164, 186)), (x - 12, 113))
    out.alpha_composite(wicks.done())
    c = Icon(lit.width, lit.height, seed=9); _chain(c, (48, 58), (146, 128), 5); _chain(c, (146, 58), (48, 128), 5)
    lock = scaled(crypt_lock(), .25); c.paste(lock, 97 - lock.width / 2, 64); chain = c.done()
    locked = B.shade(out, (124, 112, 136)); locked.alpha_composite(chain); return out, locked, chain
