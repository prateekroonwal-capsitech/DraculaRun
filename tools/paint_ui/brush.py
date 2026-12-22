"""Painting helpers for tools/paint_ui: the look of the globe menu sheet (dark rough outline, light
from the top left, blotchy tone) with Pillow only. Everything is seeded: same script, same pixels."""
import math, os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHEET = Image.open(os.path.join(ROOT, "tools", "globe_sheet", "globe_sheet.png")).convert("RGBA")
INK = (22, 12, 28)
# regions of the 1536x1024 sheet (x, y, w, h)
PIECES = {
    "gate": (12, 32, 184, 204), "castle": (876, 8, 388, 308), "cottage": (1268, 64, 256, 240),
    "tree_dead": (16, 270, 180, 214), "tree_pine": (200, 270, 144, 214), "tree_purple": (348, 320, 140, 152),
    "rocks": (476, 364, 128, 108), "rocks2": (616, 370, 134, 100), "grave_cross": (760, 324, 88, 148), "grave": (868, 352, 118, 124),
    "ruin_arch": (1004, 322, 138, 150), "fence": (1148, 368, 122, 84), "lamp_post": (1384, 322, 116, 162),
    "tombstone": (28, 492, 104, 144), "blocks": (142, 500, 140, 134), "wheel": (284, 516, 108, 108), "cart": (402, 526, 152, 104),
    "well": (552, 480, 148, 164), "iron_fence": (712, 510, 146, 118), "cat": (1072, 506, 78, 120), "barrel": (1164, 532, 80, 92),
    "lantern": (1254, 530, 50, 94), "tree_dead_small": (1312, 510, 106, 122), "coffin": (1436, 494, 80, 132),
    "bush": (296, 644, 88, 76), "grass": (14, 662, 62, 56), "cloud_a": (828, 656, 174, 74), "cloud_c": (1286, 900, 238, 108),
    "bat": (1056, 658, 142, 68), "bat_b": (1166, 880, 186, 60), "moon": (1388, 632, 128, 124), "lantern_big": (958, 884, 62, 114),
    "torch": (880, 890, 44, 110), "gold_cross": (1042, 890, 74, 108), "skull": (350, 890, 204, 114),
}
_cache = {}

def drop_scraps(img, keep=0.05):
    """Removes loose bits of neighbouring sprites: islands smaller than `keep` of the biggest."""
    a = img.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    w, h = a.size; px = a.load(); seen = bytearray(w * h); comps = []
    for y in range(h):
        for x in range(w):
            if px[x, y] and not seen[y * w + x]:
                stack = [(x, y)]; seen[y * w + x] = 1; comp = []
                while stack:
                    cx, cy = stack.pop(); comp.append((cx, cy))
                    for nx in (cx - 1, cx, cx + 1):
                        for ny in (cy - 1, cy, cy + 1):
                            if 0 <= nx < w and 0 <= ny < h and px[nx, ny] and not seen[ny * w + nx]:
                                seen[ny * w + nx] = 1; stack.append((nx, ny))
                comps.append(comp)
    big = max(len(c) for c in comps); out = img.load()
    for c in comps:
        if len(c) < keep * big:
            for x, y in c: out[x, y] = (0, 0, 0, 0)
    return img

def piece(name):
    if name not in _cache:
        x, y, w, h = PIECES[name]
        if name == "gate": blank_plaque()
        im = SHEET.crop((x, y, x + w, y + h))
        im.putalpha(im.getchannel("A").point(lambda v: max(0, min(255, int((v / 255 - 0.55) / 0.35 * 255)))))   # the sheet's haze
        im = drop_scraps(im, 0.15 if name == "cloud_c" else 0.05)
        _cache[name] = im.crop(im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox())
    return _cache[name].copy()

def blank_plaque():
    """The sheet paints a "1" on the first gate's plaque: covers it with the parchment either side."""
    px = SHEET.load(); r = random.Random(4)
    for y in range(184, 221):
        a, b = px[96, y], px[132, y]
        for x in range(97, 132):
            k = (x - 96) / 36; n = r.randrange(-4, 5); px[x, y] = tuple(max(0, min(255, int(p + (q - p) * k) + n)) for p, q in zip(a[:3], b[:3])) + (255,)

def scaled(im, s, flip=False):
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)

def tint(im, rgb, k):
    """Pulls an image towards a colour (light of the scene, distance haze), alpha kept."""
    out = Image.blend(im.convert("RGB"), Image.new("RGB", im.size, rgb), k).convert("RGBA")
    out.putalpha(im.getchannel("A")); return out

def shade(im, rgb):
    """Multiplies by a colour (night, shadow side)."""
    out = ImageChops.multiply(im.convert("RGB"), Image.new("RGB", im.size, rgb)).convert("RGBA")
    out.putalpha(im.getchannel("A")); return out

def blotches(size, cell, seed):
    """Soft uneven patches, 0..255 round 128: the uneven tone of a brush."""
    r = random.Random(seed); w, h = max(2, size[0] // cell + 2), max(2, size[1] // cell + 2)
    n = Image.new("L", (w, h)); n.putdata([r.randrange(256) for _ in range(w * h)])
    return n.resize(size, Image.BICUBIC)

def grade(size, stops):
    """Vertical colour ramp from [(0..1, rgb), ...]."""
    im = Image.new("RGB", (1, size[1])); px = im.load()
    for y in range(size[1]):
        t = y / max(1, size[1] - 1)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                k = (t - t0) / max(1e-6, t1 - t0); px[0, y] = tuple(round(a + (b - a) * k) for a, b in zip(c0, c1)); break
    return im.resize(size)

def painted(im, amount=0.12, cell=22, seed=1):
    """Uneven brush tone over an RGB image."""
    n = blotches(im.size, cell, seed).point(lambda v: 90 + v * 76 // 255 if v < 128 else 128 + (v - 128) * 76 // 127)
    return Image.blend(im, ImageChops.overlay(im, Image.merge("RGB", (n, n, n))), min(1.0, amount * 5))

class Icon:
    """One painted object on a transparent square, drawn at 4x and reduced."""
    SS = 4
    def __init__(self, w, h=None, seed=1):
        self.w, self.h = w, h or w; self.seed = seed
        self.im = Image.new("RGBA", (self.w * 4, self.h * 4)); self.r = random.Random(seed)
    def _mask(self, draw_fn):
        m = Image.new("L", self.im.size); draw_fn(ImageDraw.Draw(m)); return m
    def poly(self, pts, smooth=True, wobble=0.0):
        """Mask of a closed outline (Catmull-Rom through the points, a little hand wobble)."""
        p = [(x + self.r.uniform(-wobble, wobble), y + self.r.uniform(-wobble, wobble)) for x, y in pts]
        if smooth:
            q = []
            for i in range(len(p)):
                a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
                for s in range(10):
                    t = s / 10
                    q.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
            p = q
        return self._mask(lambda d: d.polygon([(x * 4, y * 4) for x, y in p], fill=255))
    def ellipse(self, cx, cy, rx, ry=None):
        ry = ry or rx
        return self._mask(lambda d: d.ellipse([(cx - rx) * 4, (cy - ry) * 4, (cx + rx) * 4, (cy + ry) * 4], fill=255))
    def rect(self, x0, y0, x1, y1, r=2):
        return self._mask(lambda d: d.rounded_rectangle([x0 * 4, y0 * 4, x1 * 4, y1 * 4], r * 4, fill=255))
    def line(self, pts, w):
        return self._mask(lambda d: d.line([(x * 4, y * 4) for x, y in pts], fill=255, width=int(w * 4), joint="curve"))
    def fill(self, mask, rgb, depth=6.0, light=0.55, dark=0.6, outline=2.4, rough=0.14, alpha=1.0):
        """Paints a shape: base tone, light on its top-left edge, shade on its bottom right, blotches, ink."""
        if outline:
            ink = mask.filter(ImageFilter.GaussianBlur(outline * 4 * 0.75)).point(lambda v: 255 if v > 26 else int(v * 255 / 26) if v > 14 else 0)
            self.im.alpha_composite(self._layer(INK, ink))
        soft = mask.filter(ImageFilter.GaussianBlur(depth * 4 / 2)); d = int(depth * 4 / 2.2)
        a, b = ImageChops.offset(soft, d, d), ImageChops.offset(soft, -d, -d)
        lit, dim = ImageChops.subtract(b, a), ImageChops.subtract(a, b)     # facing the light / away from it
        # Light and shade fall in crisp steps with a ragged brush edge, not as an airbrushed ramp.
        grit = blotches(self.im.size, int(max(8, depth * 3)), self.seed + 5)
        fine = blotches(self.im.size, 9, self.seed + 9)
        grit = Image.blend(grit, fine, 0.35)
        def steps(m, gain, cuts):
            m = ImageChops.add(m.point(lambda v: min(255, int(v * gain))), grit.point(lambda v: v * 3 // 10), 1, -38)
            out = Image.new("L", m.size)
            for t, k in cuts:
                out = ImageChops.lighter(out, m.point(lambda v: max(0, min(255, int((v - t) * 18))) * k // 100))
            return out
        hi = tuple(min(255, int(c + (255 - c) * 0.5)) for c in rgb); lo = tuple(int(c * 0.4 + i * 0.3) for c, i in zip(rgb, INK))
        body = Image.new("RGB", self.im.size, rgb)
        body = Image.composite(Image.new("RGB", body.size, tuple(int(c * 0.86) for c in rgb)), body, grit.point(lambda v: 150 if v > 150 else max(0, (v - 142) * 18)))
        body = Image.composite(Image.new("RGB", body.size, lo), body, steps(dim, 1.7, [(48, int(75 * dark)), (120, int(150 * dark))]))
        body = Image.composite(Image.new("RGB", body.size, hi), body, steps(lit, 1.7, [(56, int(70 * light)), (134, int(165 * light))]))
        layer = body.convert("RGBA"); layer.putalpha(mask.point(lambda v: int(v * alpha))); self.im.alpha_composite(layer)
        return self
    def _layer(self, rgb, mask):
        l = Image.new("RGBA", self.im.size, rgb + (0,)); l.putalpha(mask); return l
    def flat(self, mask, rgb, alpha=1.0, blur=0.0):
        if blur: mask = mask.filter(ImageFilter.GaussianBlur(blur * 4))
        self.im.alpha_composite(self._layer(rgb, mask.point(lambda v: int(v * alpha)))); return self
    def cracks(self, mask, n=5, rgb=INK, alpha=0.5, size=8):
        """Small chips and scratches, kept inside the shape."""
        m = Image.new("L", self.im.size); d = ImageDraw.Draw(m); box = mask.getbbox()
        for _ in range(n):
            x, y = self.r.uniform(box[0], box[2]), self.r.uniform(box[1], box[3]); a = self.r.uniform(0, 6.28); pts = [(x, y)]
            for _ in range(3):
                a += self.r.uniform(-0.8, 0.8); x += math.cos(a) * size * 1.4; y += math.sin(a) * size * 1.4; pts.append((x, y))
            d.line(pts, fill=255, width=self.r.choice([3, 4, 6]))
        return self.flat(ImageChops.multiply(m, mask), rgb, alpha)
    def paste(self, im, x, y):
        big = im.resize((im.width * 4, im.height * 4), Image.LANCZOS); self.im.alpha_composite(big, (int(x * 4), int(y * 4))); return self
    def glow(self, cx, cy, r, rgb, alpha=0.6):
        g = Image.new("RGBA", self.im.size, rgb + (0,)); g.putalpha(self.ellipse(cx, cy, r * 0.55).filter(ImageFilter.GaussianBlur(r * 4 * 0.28)).point(lambda v: int(v * alpha)))
        g.alpha_composite(self.im); self.im = g; return self
    def done(self):
        return self.im.resize((self.w, self.h), Image.LANCZOS)
