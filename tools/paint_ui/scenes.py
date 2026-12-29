"""Level pictures, story cards and panel emblems, composed from the globe sheet's painted pieces on
its painted cobbles and grass. The sun is low in every picture (it will not set) and every object
throws a long shadow: that is the game. The castle comes closer level by level."""
import math, os
from PIL import Image, ImageChops, ImageDraw, ImageFilter
import brush as B
from brush import Icon, piece, scaled, shade, tint
from icons import CAPE, CRIMSON, WINE, GOLD, BRASS, STONE, STONE_D, BONE, HAIR, SKIN, NIGHT, star, sun_key

TEX = {n: Image.open(os.path.join(B.ROOT, "tools", "globe_sheet", n + ".png")).convert("RGB") for n in ("grass", "road")}
DUSK = [(0, (52, 28, 78)), (.45, (138, 52, 92)), (.8, (226, 116, 74)), (1, (250, 176, 96))]
EMBER = [(0, (40, 18, 58)), (.5, (128, 34, 62)), (.85, (214, 82, 54)), (1, (244, 142, 74))]
VIOLET = [(0, (30, 20, 62)), (.5, (86, 44, 112)), (.85, (190, 86, 98)), (1, (240, 150, 92))]
DARK = [(0, (14, 10, 34)), (.6, (36, 24, 70)), (1, (74, 46, 104))]
WALL, ROOF, WOOD = (142, 128, 158), (150, 36, 44), (104, 66, 56)

# ── Figures and buildings the sheet has no piece for ──

def count_back():
    """The Count seen from behind, cape to the ground."""
    i = Icon(150, 270, seed=61)
    cape = [(75, 72), (98, 76), (112, 102), (120, 160), (134, 224), (140, 256), (118, 248), (104, 260), (88, 250), (75, 262), (60, 251), (46, 260), (32, 249), (10, 257), (17, 222), (30, 160), (38, 102), (52, 76)]
    i.fill(i.poly([(x + (6 if x > 75 else -6 if x < 75 else 0), y + 3) for x, y in cape]), CRIMSON, 6)
    i.fill(i.poly(cape), (58, 44, 84), 14, light=0.75)
    for pts in ([(75, 96), (73, 170), (76, 246)], [(54, 102), (46, 170), (40, 244)], [(96, 102), (104, 170), (112, 242)]): i.flat(i.line(pts, 2.6), B.INK, 0.6)
    i.fill(i.poly([(75, 74), (98, 66), (124, 34), (126, 70), (108, 98), (75, 88), (42, 98), (24, 70), (26, 34), (52, 66)]), CRIMSON, 7, light=0.6)          # collar, lining towards us
    i.fill(i.poly([(63, 50), (87, 50), (90, 72), (75, 78), (60, 72)]), SKIN, 5, outline=1.6)
    for e in (-1, 1): i.fill(i.poly([(75 + e * 19, 38), (75 + e * 29, 28), (75 + e * 26, 48), (75 + e * 18, 52)]), SKIN, 3, outline=1.8)
    i.fill(i.poly([(75, 8), (92, 14), (97, 34), (92, 54), (84, 64), (75, 60), (66, 64), (58, 54), (53, 34), (58, 14)]), (48, 36, 64), 9, light=0.9)
    for x in (66, 75, 84): i.flat(i.line([(75 + (x - 75) * .4, 14), (x, 34), (x, 54)], 1.8), B.INK, 0.55)
    i.fill(i.poly([(75, 92), (106, 90), (114, 108), (75, 112), (36, 108), (44, 90)]), (58, 44, 84), 6, light=0.75); return i.done()

def watchman(flip=False):
    """Village watchman: long coat, wide hat, pitchfork, lantern held out."""
    i = Icon(170, 270, seed=67); COAT, LEATHER = (122, 76, 54), (74, 46, 48)
    i.fill(i.line([(140, 62), (130, 262)], 5), (132, 86, 62), 3); i.fill(i.line([(126, 18), (127, 56), (156, 59), (157, 20)], 4.5), STONE, 2); i.fill(i.line([(142, 12), (141, 62)], 4.5), STONE, 2)
    for x, d in ((74, -5), (102, 5)): i.fill(i.poly([(x - 9, 206), (x + 10, 206), (x + 9 + d, 248), (x + 16 + d * 2, 262), (x - 14 + d * 2, 262), (x - 8 + d, 246)]), LEATHER, 5)
    i.fill(i.poly([(88, 98), (108, 104), (116, 140), (126, 214), (108, 222), (92, 214), (76, 223), (52, 216), (60, 140), (68, 104)]), COAT, 12)
    i.flat(i.line([(90, 110), (92, 214)], 2.6), B.INK, 0.7); i.fill(i.poly([(58, 158), (118, 158), (119, 170), (57, 170)], False), LEATHER, 3, outline=2); i.fill(i.rect(84, 157, 98, 171, 2), GOLD, 3, outline=1.6)
    i.fill(i.poly([(106, 108), (122, 114), (142, 142), (136, 154), (126, 150), (108, 130)]), COAT, 6); i.fill(i.ellipse(136, 150, 8), (214, 160, 128), 4)
    i.fill(i.poly([(72, 108), (58, 112), (32, 128), (30, 142), (44, 142), (74, 130)]), COAT, 6); i.fill(i.ellipse(32, 137, 8), (214, 160, 128), 4)
    i.fill(i.poly([(66, 98), (88, 106), (112, 98), (108, 114), (88, 120), (68, 113)]), CRIMSON, 5)                                                       # scarf
    i.fill(i.poly([(88, 48), (106, 56), (108, 78), (98, 96), (88, 100), (78, 96), (68, 78), (70, 56)]), (218, 164, 130), 8)
    i.fill(i.poly([(88, 76), (106, 78), (104, 94), (94, 108), (88, 112), (82, 108), (72, 94), (70, 78)]), (150, 84, 50), 5); i.flat(i.line([(80, 88), (88, 86), (97, 88)], 2.4), (60, 22, 26))
    i.fill(i.poly([(85, 66), (92, 66), (94, 79), (83, 79)]), (226, 160, 126), 3, outline=1.6)
    for x in (78, 98): i.flat(i.ellipse(x, 67, 2.6), B.INK); i.flat(i.line([(x - 6, 62 if x > 88 else 59), (x + 6, 59 if x > 88 else 62)], 2.8), (70, 38, 30))
    i.fill(i.poly([(40, 58), (66, 50), (74, 22), (102, 20), (108, 50), (136, 56), (110, 64), (88, 61), (66, 65)]), (78, 54, 74), 7); i.fill(i.poly([(69, 44), (107, 43), (108, 52), (67, 53)]), CRIMSON, 3, outline=1.6)
    l = scaled(piece("lantern"), 0.74); i.paste(l, 30 - l.width / 2, 142); out = i.done(); return out.transpose(Image.FLIP_LEFT_RIGHT) if flip else out

def gargoyle():
    """Stone gargoyle on its pillar."""
    i = Icon(230, 300, seed=71); S1, S2 = (138, 126, 160), (104, 92, 128)
    i.fill(i.rect(74, 176, 156, 270, 2), S2, 9); i.fill(i.rect(60, 262, 170, 290, 3), S1, 7); i.fill(i.rect(62, 164, 168, 184, 3), S1, 6)
    for y in (206, 238): i.flat(i.line([(76, y), (154, y + 1)], 2), B.INK, 0.6)
    for x, y0, y1 in ((112, 184, 206), (96, 206, 238), (132, 206, 238), (114, 238, 262)): i.flat(i.line([(x, y0), (x, y1)], 2), B.INK, 0.6)
    w = [(118, 96), (150, 58), (196, 18), (222, 30), (214, 60), (224, 92), (200, 96), (194, 122), (172, 112), (158, 136), (126, 126)]
    i.fill(i.poly(w), S2, 9); i.fill(i.poly([(230 - x, y) for x, y in w]), S2, 9)
    i.fill(i.poly([(115, 84), (140, 96), (148, 130), (156, 166), (74, 166), (82, 130), (90, 96)]), S1, 12)
    for e in (-1, 1): i.fill(i.poly([(115 + e * 14, 132), (115 + e * 40, 140), (115 + e * 44, 168), (115 + e * 14, 168)]), S1, 7); i.fill(i.poly([(115 + e * 12, 52), (115 + e * 30, 26), (115 + e * 26, 60)]), S1, 4)
    i.fill(i.poly([(115, 42), (136, 54), (138, 76), (126, 96), (104, 96), (92, 76), (94, 54)]), S1, 8)
    for e in (-1, 1): i.fill(i.poly([(115 + e * 6, 70), (115 + e * 17, 62), (115 + e * 16, 73)]), (255, 150, 60), 2, outline=1.4)
    i.flat(i.line([(102, 86), (110, 83), (120, 84), (129, 86)], 2.6), B.INK, 0.8); i.cracks(i.rect(66, 170, 164, 288), 7, size=8); return i.done()

def bricks(i, x0, y0, x1, y1):
    for n, y in enumerate(range(int(y0) + 14, int(y1), 17)):
        for x in range(int(x0) + (8 if n % 2 else 22), int(x1) - 14, 34):
            if i.r.random() < 0.55: i.fill(i.rect(x, y, min(x1 - 4, x + i.r.randrange(13, 24)), y + 9, 2), tuple(c + i.r.randrange(-16, 14) for c in WALL), 3, outline=0.8, light=0.35)

def lit_window(i, x, y, w, h, c=(255, 190, 84)):
    i.fill(i.poly([(x - w, y + h), (x - w, y), (x - w * .6, y - h * .5), (x, y - h * .8), (x + w * .6, y - h * .5), (x + w, y), (x + w, y + h)]), c, 5, outline=2.6)
    i.flat(i.line([(x, y - h * .75), (x, y + h)], 2.4), B.INK); i.flat(i.line([(x - w, y + h * .2), (x + w, y + h * .2)], 2.4), B.INK)

def chapel():
    i = Icon(300, 330, seed=73)
    i.fill(i.poly([(96, 190), (96, 316), (290, 316), (290, 206)], False), WALL, 12); bricks(i, 100, 200, 288, 316)
    i.fill(i.poly([(86, 200), (118, 134), (262, 134), (298, 212), (270, 206)], False, 1), ROOF, 10)
    for y in (152, 170, 188): i.flat(i.line([(112 - (y - 134) * .5, y), (274 + (y - 134) * .45, y + 2)], 2), B.INK, 0.5)
    i.fill(i.poly([(28, 128), (112, 128), (116, 318), (24, 318)], False, 1), WALL, 12); bricks(i, 28, 132, 112, 316)
    i.fill(i.poly([(16, 136), (70, 34), (124, 136)], False, 1), ROOF, 10)
    c = scaled(piece("gold_cross"), 0.42); i.paste(c, 70 - c.width / 2, 0)
    i.fill(i.ellipse(70, 172, 17), (214, 52, 58), 5); i.flat(i.line([(70, 155), (70, 189)], 2.4), B.INK); i.flat(i.line([(53, 172), (87, 172)], 2.4), B.INK)
    i.fill(i.poly([(48, 318), (48, 262), (56, 242), (70, 234), (84, 242), (92, 262), (92, 318)]), WOOD, 6)
    for x in (146, 196, 246): lit_window(i, x, 240, 12, 34)
    return i.done()

def bell_tower():
    i = Icon(170, 380, seed=79)
    i.fill(i.poly([(40, 130), (130, 130), (142, 368), (28, 368)], False, 1), WALL, 13); bricks(i, 40, 136, 130, 366)
    i.fill(i.rect(26, 122, 144, 138, 3), STONE_D, 5); i.fill(i.rect(40, 66, 130, 124, 2), NIGHT, 8, light=.2)
    i.fill(i.poly([(85, 72), (94, 78), (100, 104), (108, 114), (62, 114), (70, 104), (76, 78)]), GOLD, 7)
    for x in (34, 124): i.fill(i.rect(x, 62, x + 13, 126, 2), WALL, 5)
    i.fill(i.poly([(16, 70), (85, 4), (154, 70)], False, 1), ROOF, 10); i.flat(i.line([(44, 48), (126, 48)], 2), B.INK, 0.5)
    lit_window(i, 85, 190, 11, 24); i.fill(i.poly([(66, 368), (66, 318), (85, 300), (104, 318), (104, 368)]), WOOD, 6); return i.done()

# ── The stage ──

def _coeffs(dst, src):
    rows = []
    for (x, y), (u, v) in zip(dst, src): rows += [[x, y, 1, 0, 0, 0, -u * x, -u * y, u], [0, 0, 0, x, y, 1, -v * x, -v * y, v]]
    for c in range(8):
        p = max(range(c, 8), key=lambda r: abs(rows[r][c])); rows[c], rows[p] = rows[p], rows[c]
        rows[c] = [v / rows[c][c] for v in rows[c]]
        for r in range(8):
            if r != c: k = rows[r][c]; rows[r] = [a - k * b for a, b in zip(rows[r], rows[c])]
    return [r[8] for r in rows]

def cottages():
    """The sheet's one cottage with other roofs, so a street isn't the same house repeated."""
    out = {"cottage": piece("cottage")}
    for name, k in (("cottage_slate", (.36, .46, .72)), ("cottage_moss", (.40, .52, .38)), ("cottage_thatch", (.86, .60, .30))):
        im = piece("cottage"); px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and r > 60 and r > g * 2.1 and r > b * 1.7 and y < im.height * .72: v = r * 1.12; px[x, y] = (int(min(255, v * k[0])), int(min(255, v * k[1])), int(min(255, v * k[2])), a)
        out[name] = im
    return out

def low_sun(size):
    """The sun that will not set: a plain blazing disc, no craters."""
    i = Icon(200, seed=91)
    i.fill(i.ellipse(100, 100, 92), (255, 196, 92), 26, light=0.5, dark=0.3, outline=0); i.flat(i.ellipse(100, 100, 74), (255, 224, 138), 0.85, 3); i.flat(i.ellipse(96, 95, 50), (255, 244, 196), 0.9, 5)
    return scaled(i.done(), size / 184)

def bat_plaque(gate):
    """The gate with the Count's bat inked on its (blank) plaque."""
    b = scaled(piece("bat"), .3); l = Image.new("RGBA", b.size, (52, 26, 40, 0)); l.putalpha(b.getchannel("A")); gate = gate.copy(); gate.alpha_composite(l, (86 - b.width // 2, 158)); return gate

class Scene:
    def __init__(self, w, h, sky=DUSK, horizon=0.52, sun=(0.7, 0.36), sun_size=0.34, seed=1, night=False, castle=0.0, castle_x=0.3, road=(0.5, 0.0), clouds=2):
        self.w, self.h, self.hz, self.seed, self.night = w, h, int(h * horizon), seed, night
        self.sun = (sun[0] * w, sun[1] * h); self.r = __import__("random").Random(seed)
        im = B.painted(B.grade((w, h), [(0, sky[0][1])] + [(t * horizon, c) for t, c in sky[1:]] + [(1, sky[-1][1])]), 0.035, w // 12, seed)
        self.im = im.convert("RGBA")
        glow = Image.new("L", (w, h)); r = sun_size * h
        ImageDraw.Draw(glow).ellipse([self.sun[0] - r * .8, self.sun[1] - r * .8, self.sun[0] + r * .8, self.sun[1] + r * .8], fill=150)
        self._wash((255, 214, 140) if not night else (150, 140, 210), glow.filter(ImageFilter.GaussianBlur(r * .45)))
        m = scaled(piece("moon"), sun_size * h / 118) if night else low_sun(sun_size * h)
        self.im.alpha_composite(m, (int(self.sun[0] - m.width / 2), int(self.sun[1] - m.height / 2)))
        for n in range(clouds):
            c = tint(scaled(piece("cloud_a" if n % 2 else "cloud_c"), h / 640 * self.r.uniform(.9, 1.5), n % 2 == 0), sky[1][1], 0.35)
            self.im.alpha_composite(c, (max(0, int(self.r.uniform(-.02, .8) * w)), int(self.r.uniform(.03, .28) * h)))
        if castle:
            c = scaled(piece("castle"), castle * h / 300); c = tint(c, sky[2][1], max(0.0, 0.62 - castle * 0.75))
            self._clip(c, castle_x * w - c.width / 2, self.hz + h * .035 - c.height)
        self._hills(sky)
        self._ground(road)
    def _wash(self, rgb, mask):
        l = Image.new("RGBA", self.im.size, rgb + (0,)); l.putalpha(mask); self.im.alpha_composite(l)
    def _clip(self, im, x, y):
        l = Image.new("RGBA", self.im.size); l.paste(im, (int(x), int(y))); self.im.alpha_composite(l)
    def _hills(self, sky):
        for k, (rgb, up) in enumerate((((92, 48, 92) if not self.night else (34, 26, 62), .075), ((56, 40, 70) if not self.night else (24, 20, 46), .035))):
            m = Image.new("L", self.im.size); pts = [(0, self.h)]
            for x in range(0, self.w + 41, 40): pts.append((x, self.hz - self.h * up * (0.5 + 0.5 * math.sin(x / self.w * (5 + 4 * k) + self.seed * 1.7 + k)) - 2))
            ImageDraw.Draw(m).polygon(pts + [(self.w, self.h)], fill=255); self._wash(rgb, m)
    def _ground(self, road):
        w, h, hz = self.w, self.h, self.hz; gh = h - hz
        g = TEX["grass"].resize((700, 700)).transform((w, gh), Image.PERSPECTIVE, _coeffs([(0, 0), (w, 0), (w * 1.6, gh), (-w * .6, gh)], [(0, 0), (700, 0), (700, 700), (0, 700)]), Image.BICUBIC)
        far, bend = road[0] * w, road[1]; half0, half1 = w * .035, w * .30; near = w * (road[0] - bend)
        t = TEX["road"].crop((100, 0, 624, 2172)); tw, th = t.size
        quad = [(far - half0, 0), (far + half0, 0), (near + half1, gh), (near - half1, gh)]
        rd = t.transform((w, gh), Image.PERSPECTIVE, _coeffs(quad, [(0, 0), (tw, 0), (tw, th), (0, th)]), Image.BICUBIC)
        m = Image.new("L", (w * 2, gh * 2)); ImageDraw.Draw(m).polygon([(x * 2, y * 2) for x, y in quad], fill=255)
        ink = m.resize((w, gh), Image.LANCZOS); g = Image.composite(Image.new("RGB", g.size, B.INK), g, ink.filter(ImageFilter.GaussianBlur(5)).point(lambda v: min(255, v * 2)))
        g.paste(rd, (0, 0), ink)
        light = (255, 206, 150) if not self.night else (120, 124, 190)
        g = ImageChops.multiply(ImageChops.add(g, Image.new("RGB", g.size, (40, 26, 22) if not self.night else (10, 10, 24))), Image.new("RGB", g.size, light))
        self.im.paste(g, (0, hz)); self.gmask = Image.new("L", self.im.size); self.gmask.paste(255, (0, hz, w, h))
    def put(self, im, x, y, s=1.0, flip=False, shadow=1.0, dim=0.0):
        """Stands a piece with its foot centre at (x, y), as shares of the picture, on its long shadow (none for Dracula: shadow=0)."""
        if isinstance(im, str): im = HOUSES[im] if im in HOUSES else bat_plaque(piece(im)) if im == "gate" else piece(im)
        im = scaled(im, s * self.h / 320, flip); px, py = x * self.w, y * self.h
        if shadow:
            a = im.getchannel("A"); L = max(8, int(a.height * 1.15 * shadow)); dx = (px - self.sun[0]) / self.w * 1.9
            a = a.transpose(Image.FLIP_TOP_BOTTOM).resize((a.width, L)); W = a.width + int(abs(dx) * L) + 2; off = 0 if dx > 0 else int(-dx * L)
            a = a.transform((W, L), Image.AFFINE, (1, -dx, -off, 0, 1, 0), Image.BILINEAR)
            m = Image.new("L", self.im.size); m.paste(a, (int(px - im.width / 2 - off), int(py - a.height * .06 - 2)))
            m = ImageChops.multiply(m.filter(ImageFilter.GaussianBlur(1.6)), self.gmask); self._wash((20, 10, 34), m.point(lambda v: v * 165 // 255))
        im = shade(im, (236, 214, 226) if not self.night else (150, 150, 206))
        if dim: im = tint(im, (120, 60, 90) if not self.night else (40, 34, 80), dim)
        self._clip(im, px - im.width / 2, py - im.height); return self
    def glow(self, x, y, r, rgb=(255, 196, 92), a=150):
        m = Image.new("L", self.im.size); r *= self.h; x *= self.w; y *= self.h
        ImageDraw.Draw(m).ellipse([x - r * .6, y - r * .6, x + r * .6, y + r * .6], fill=a); self._wash(rgb, m.filter(ImageFilter.GaussianBlur(r * .32))); return self
    def cone(self, x, y, x2, y2, spread, a=95):
        """The watchman's light on the ground."""
        m = Image.new("L", self.im.size); ImageDraw.Draw(m).polygon([(x * self.w, y * self.h), (x2 * self.w, (y2 - spread) * self.h), (x2 * self.w, (y2 + spread) * self.h)], fill=a)
        self._wash((255, 210, 96), m.filter(ImageFilter.GaussianBlur(self.h * .012))); return self
    def bats(self, *at):
        for n, (x, y, s) in enumerate(at):
            b = scaled(piece("bat_b" if n % 2 else "bat"), s * self.h / 320, n % 3 == 1); self._clip(b, x * self.w - b.width / 2, y * self.h)
        return self
    def done(self, size=None):
        v = Image.new("L", self.im.size, 120); ImageDraw.Draw(v).ellipse([-self.w * .12, -self.h * .2, self.w * 1.12, self.h * 1.15], fill=0)
        self._wash((14, 6, 24), v.filter(ImageFilter.GaussianBlur(self.h * .16)))
        im = self.im.convert("RGB"); return im.resize(size, Image.LANCZOS) if size else im

HOUSES = cottages()

# ── 15 level pictures ──

def tiles():
    def S(n, **k): return Scene(960, 480, seed=n, castle=k.pop("castle", 0.12 + n * 0.02), **k)
    c, w, g, ch, bt = count_back(), watchman(), gargoyle(), chapel(), bell_tower(); hz = 0.6
    t = {}
    t["intro_first_steps"] = S(1, sun=(.78, .4)).put("cottage", .14, .74, .78, True).put("cottage_slate", .9, .72, .7).put("lamp_post", .3, .83, .8, True).put(c, .5, .9, .5, shadow=0)
    t["intro_sunlit_street"] = S(2, sun=(.5, .36), sun_size=.46).put("cottage_thatch", .1, .78, .84, True).put("cottage_moss", .91, .77, .84).put("tree_dead_small", .27, .7, .7).put("barrel", .74, .86, .6)
    t["intro_turn_the_sun"] = S(3, sun=(.56, .33), sun_size=.62, clouds=0).put("cottage", .12, .8, .8, True).put("cottage_slate", .9, .8, .8).put("tree_pine", .28, .7, .6).put("tree_pine", .74, .7, .55).glow(.5, .7, .3).put(sun_key(), .5, .97, 1.15)   # The Lost Key (the id is older)
    t["intro_corner"] = S(4, sun=(.2, .4), road=(.62, .3), castle_x=.8).put("ruin_arch", .62, .74, .95).put("cottage_moss", .9, .84, .85).put("blocks", .13, .82, .8).put("tree_dead", .33, .72, .6)
    t["intro_watchman"] = S(5, sky=EMBER, sun=(.8, .38), castle_x=.5).put("cottage_thatch", .12, .74, .76, True).put("fence", .86, .84, .9).cone(.44, .8, 1.0, .84, .14).put(w.transpose(Image.FLIP_LEFT_RIGHT), .4, .93, 0.65).glow(.475, .74, .2)
    t["1"] = S(6, sky=EMBER, sun=(.76, .42), sun_size=.44, castle_x=.12).put("cottage", .93, .76, .78).put("tree_dead", .17, .8, .75).put(g, .47, .93, .86)
    t["2"] = S(7, sky=DUSK, sun=(.86, .36), castle_x=.12).put(ch, .46, .82, .74).put("grave", .14, .88, .6).put("grave_cross", .25, .8, .5).put("tombstone", .8, .87, .62).put("tree_purple", .93, .78, .75)
    t["3"] = S(8, sky=EMBER, sun=(.5, .34), castle_x=.82).put("blocks", .2, .8, 1.0).put(B.scaled(piece("blocks"), 1, True), .8, .8, 1.0).put("iron_fence", .5, .74, .74).put("cart", .47, .94, 1.0).put("wheel", .72, .93, .6)
    t["rooftop_gaps"] = S(9, sky=VIOLET, sun=(.5, .4), sun_size=.4, castle_x=.5, clouds=3).put("cottage_slate", .13, 1.2, 1.55, True, 0).put("cottage_thatch", .89, 1.24, 1.6, False, 0).bats((.5, .18, .8), (.64, .34, .42)).put(c, .52, .93, .42, shadow=0)
    t["market_square"] = S(10, sun=(.16, .38), castle_x=.78).put("cottage_moss", .1, .74, .7, True).put("cottage", .93, .75, .74).put("well", .47, .88, .98).put("barrel", .7, .9, .74).put("barrel", .78, .86, .62).put("cart", .22, .92, .7)
    t["village_edge"] = S(11, sky=EMBER, sun=(.62, .4), castle_x=.3).put("tree_pine", .08, .82, .95).put("tree_pine", .19, .75, .7).put("cottage_slate", .84, .78, .86).put("fence", .35, .84, .85).put("fence", .52, .88, .85, True).put("bush", .68, .86, .7)
    t["lantern_lane"] = S(12, sky=VIOLET, sun=(.88, .36), sun_size=.26, castle_x=.5)
    for x, y, s in ((.4, .68, .42), (.62, .68, .42), (.3, .77, .72), (.73, .77, .72), (.13, .93, 1.12), (.9, .93, 1.12)):
        t["lantern_lane"].put("lamp_post", x, y, s, x < .5).glow(x + (-.085 if x < .5 else .085) * s * .52 * 1.6, y - .26 * s * 1.0, .16 * s + .03)
    t["village_watch"] = S(13, sky=EMBER, sun=(.5, .3), sun_size=.36, castle_x=.14).put("cottage_moss", .9, .76, .74).put("cottage_thatch", .1, .82, .82, True).put("tree_dead", .72, .74, .62).put("iron_fence", .34, .84, .8).put(w, .57, .93, 0.59).glow(.51, .77, .16)
    t["two_watchmen"] = S(14, sky=VIOLET, sun=(.5, .4), sun_size=.4, castle_x=.5).put("blocks", .07, .8, .85).put("cottage", .93, .76, .72).cone(.29, .78, .66, .88, .1, 75).cone(.71, .78, .34, .86, .1, 75).put(w.transpose(Image.FLIP_LEFT_RIGHT), .25, .92, 0.65).put(w, .75, .92, 0.65).glow(.325, .74, .16).glow(.675, .74, .16)
    t["bell_gate"] = S(15, sky=EMBER, sun=(.2, .36), castle=.62, castle_x=.76).put(bt, .4, .84, .62).put("gate", .7, .86, .8).put("iron_fence", .14, .84, .9).put("tombstone", .9, .92, .7)
    t["sunrise_run"] = S(16, sky=[(0, (92, 52, 96)), (.4, (214, 112, 84)), (.8, (252, 186, 96)), (1, (255, 226, 150))], sun=(.5, .47), sun_size=.8, castle=0, clouds=1)
    t["sunrise_run"].put("fence", .15, .8, .8).put("fence", .85, .8, .8, True).put("tree_dead_small", .27, .66, .5).put("tree_pine", .9, .66, .55).put(c, .5, .94, .9, shadow=.4)
    return {n: s.done((640, 320)) for n, s in t.items()}

# ── Story cards ──

def cards():
    c, w, bt = count_back(), watchman(), bell_tower(); W, H = 1280, 800; out = {}
    a = Scene(W, H, sky=DUSK, horizon=.5, sun=(.63, .33), sun_size=.4, seed=21, castle=.2, castle_x=.27, clouds=3)
    a.put("cottage_slate", .2, .66, .52, True).put("cottage_thatch", .86, .67, .56).put("tree_dead_small", .36, .6, .42).put("lamp_post", .77, .74, .56, False).put("grave_cross", .12, .82, .5).put("blocks", .95, .9, .9).put(c, .45, .95, .84, shadow=0).bats((.18, .1, .42), (.4, .2, .25))
    out["act1_old_town"] = a
    b = Scene(W, H, sky=EMBER, horizon=.5, sun=(.24, .3), sun_size=.32, seed=22, castle=.28, castle_x=.66, clouds=2)
    b.put(bt, .45, .64, .45).put("cottage_moss", .82, .66, .54).put("fence", .66, .7, .5).put("tree_pine", .97, .74, .62).cone(.6, .7, .22, .84, .09, 80).put(w, .64, .83, 0.50).glow(.606, .705, .11).put("well", .87, .93, .72).put("tree_dead", .12, .98, 1.12, False).put(c, .2, .97, .66, shadow=0)
    out["act2_village"] = b
    n = Scene(W, H, sky=DARK, horizon=.54, sun=(.68, .26), sun_size=.4, seed=23, night=True, castle=.5, castle_x=.3, clouds=3)
    n.put("tree_dead", .92, .86, .9).put("gate", .3, .72, .36).put("tombstone", .1, .86, .55).put("grave_cross", .8, .72, .4).put(c, .54, .95, .8, shadow=0).bats((.5, .1, .4), (.84, .16, .3), (.42, .24, .22), (.6, .3, .18))
    d = ImageDraw.Draw(n.im); [d.ellipse([x, y, x + q, y + q], fill=(236, 226, 250, 255)) for x, y, q in ((n.r.randrange(W), n.r.randrange(int(H * .36)), n.r.choice([2, 2, 3, 4])) for _ in range(70)) if abs(x - .68 * W) > 190 or abs(y - .26 * H) > 170]
    out["ending_night"] = n
    return {k: v.done((1024, 640)) for k, v in out.items()}

# ── What stands behind every level ──

def backdrop(castle=False):
    """The end of the world behind a level, 110 x 27.5 m: hills and a wood, the castle only for the last level; no sky (Backdrop.tscn, unshaded, haze painted in)."""
    W, H = 2048, 512; r = __import__("random").Random(77); im = Image.new("RGBA", (W, H))
    def stand(name, x, foot, s, rgb, k, flip=False):
        p = tint(scaled(piece(name), s, flip), rgb, k); l = Image.new("RGBA", im.size); l.paste(p, (int(x - p.width / 2), int(foot - p.height))); im.alpha_composite(l)
    def hill(rgb, y, up, waves, phase):
        m = Image.new("L", (W * 2, H * 2)); pts = [(x * 2, 2 * (y - up * (0.5 + 0.5 * math.sin(x / W * waves + phase)) - up * 0.18 * math.sin(x / W * waves * 3.3 + phase * 2))) for x in range(0, W + 9, 8)]
        ImageDraw.Draw(m).polygon(pts + [(W * 2, H * 2), (0, H * 2)], fill=255); m = m.resize((W, H), Image.LANCZOS)
        ink = ImageChops.lighter(m, ImageChops.offset(m, 0, -3)); ink.paste(0, (0, 0, W, 2))
        for c, mask in ((Image.new("RGB", (W, H), tuple(v * 6 // 10 for v in rgb)), ink), (B.painted(Image.new("RGB", (W, H), rgb), 0.05, 30, waves), m)):
            l = c.convert("RGBA"); l.putalpha(mask); im.alpha_composite(l)
    for name, x, y, s in (("cloud_c", 330, 120, 1.0), ("cloud_a", 700, 70, .9), ("cloud_c", 1330, 96, .8), ("cloud_a", 1190, 208, .72), ("cloud_c", 846, 262, .5), ("cloud_a", 1760, 130, 1.1), ("cloud_a", 90, 210, .8), ("cloud_c", 1010, 60, .6)):
        stand(name, x, y, s, (150, 66, 98), 0.55, r.random() < .5)
    hill((112, 52, 92), 400, 120, 13, 1.1)
    hill((86, 42, 84), 420, 78, 9, 4.6)
    if castle: stand("castle", W / 2 - 40, 398, 0.68, (112, 50, 92), 0.30)
    hill((62, 34, 72), 432, 46, 17, 2.2)
    for foot, dark, n, s0, s1 in ((448, 0.62, 58, .34, .56), (478, 0.48, 46, .46, .74), (508, 0.36, 40, .5, .86)):   # the wood, row by row
        for k in range(n):
            x = (k + r.uniform(.1, .9)) * W / n; mid = min(1.0, abs(x - W / 2 + 40) / 170)   # lower in the middle: the castle's gate shows
            stand(r.choice(["tree_pine"] * 5 + ["tree_dead_small", "tree_purple"]), x, foot + r.randrange(-6, 7), r.uniform(s0, s1) * (.62 + .38 * mid), (40, 24, 58), dark, r.random() < .5)
    for k in range(64): stand("bush", (k + r.random()) * W / 64, H + 14, r.uniform(.6, 1.0), (30, 20, 46), 0.5, r.random() < .5)
    return im

# ── Panel emblems ──

def emblems():
    def E(seed): return Icon(480, 264, seed=seed)
    out = {}
    from icons import count                                                                                                      # burned: the Count singed under the sun
    i = E(81); z = low_sun(176); i.glow(240, 96, 122, (255, 160, 60), .7); i.paste(z, 240 - z.width / 2, 12); count(i, 240, 194, 1.02, "singed")
    for x, y, q, f in ((150, 40, .5, False), (262, 22, .42, True), (196, 6, .3, False)): i.paste(tint(scaled(piece("cloud_a"), q, f), (150, 138, 160), .72), x, y)
    for x, y in ((186, 236), (208, 246), (286, 238), (302, 226), (262, 250)): i.flat(i.ellipse(x, y, 6), (255, 130, 40), .9, 2); i.flat(i.ellipse(x, y, 2.6), (255, 228, 130))
    out["emblem_burned"] = i.done()
    i = E(82); i.glow(212, 150, 118, (255, 186, 80), .75)                                                                       # caught: his lantern and pitchfork
    f = Icon(480, 264, seed=82); f.fill(f.line([(262, 96), (262, 250)], 11), WOOD, 5); f.fill(f.line([(228, 18), (230, 70), (240, 84), (284, 84), (294, 70), (296, 18)], 9), STONE, 4); f.fill(f.line([(262, 10), (262, 100)], 9), STONE, 4)
    i.im.alpha_composite(f.im.rotate(-17, Image.BICUBIC, center=(262 * 4, 150 * 4), translate=(110, 0))); l = scaled(piece("lantern_big"), 1.75); i.paste(l, 212 - l.width / 2, 250 - l.height); out["emblem_caught"] = i.done()
    i = E(83); i.glow(240, 140, 120, (255, 196, 96), .55); g = scaled(bat_plaque(piece("gate")), 1.24); i.paste(g, 240 - g.width / 2, 258 - g.height); out["emblem_complete"] = i.done()
    i = E(84); q = scaled(piece("coffin"), 1.72); i.glow(240, 136, 104, (170, 90, 200), .4); i.paste(q, 240 - q.width / 2, 254 - q.height)                     # exit: his coffin between candles
    for e in (-1, 1): z = scaled(piece("torch"), 1.05); i.glow(240 + e * 122, 160, 46, (255, 180, 80), .6); i.paste(z, 240 + e * 122 - z.width / 2, 250 - z.height)
    out["emblem_exit"] = i.done()
    i = E(85); i.glow(240, 120, 124, (255, 214, 150), .5); m = scaled(piece("moon"), 1.62); i.paste(m, 240 - m.width / 2, 24)                                # pause: a cloud over the moon
    z = scaled(piece("cloud_a"), 1.35); i.paste(z, 236, 150); z = scaled(piece("cloud_c"), .82, True); i.paste(z, 84, 166); z = scaled(piece("bat"), .8); i.paste(z, 214, 62); out["emblem_pause"] = i.done()
    return out
