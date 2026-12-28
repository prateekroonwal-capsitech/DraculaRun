"""The game's own letters, drawn by a person on paper.
    python tools/paint_ui/letters.py sheet            writes letters_sheet.png beside this file: print it on A4
    python tools/paint_ui/letters.py font <photo>     photo or scan of the filled sheet -> game/assets/fonts/CountShadow.ttf
Draw with a thick black pen on the lower blue line, up to the upper one. Small letters are the capitals, smaller.
Then: base_font in game/assets/ui/gothic_theme.tres, FONT in extras.py, and run paint_ui.py --extras for the logo."""
import os, struct, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps
import brush as B
from scenes import _coeffs

CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,'!?-&:()+/"      # 6 x 8 boxes
W, H, COLS, CELL, X0, Y0 = 2480, 3508, 6, 372, 124, 300        # A4 at 300 dpi
BASE, CAP = 290, 70                                            # the two blue lines in a box
MARKS = [(60, 60), (W - 60, 60), (W - 60, H - 60), (60, H - 60)]   # middles of the black corner squares
BLUE, SMALL, UNIT = (176, 208, 244), 0.8, 700 / (BASE - CAP)
OUT = os.path.join(B.ROOT, "game", "assets", "fonts", "CountShadow.ttf")

def box(n): return X0 + n % COLS * CELL, Y0 + n // COLS * CELL

def sheet():
    im = Image.new("RGB", (W, H), "white"); d = ImageDraw.Draw(im); f = ImageFont.load_default(44)
    for x, y in MARKS: d.rectangle([x - 40, y - 40, x + 40, y + 40], fill="black")
    d.text((W / 2, 130), "One letter in each box, thick black pen, from the lower line up to the upper one.", font=f, fill=(90, 130, 190), anchor="mm")
    d.text((W / 2, 200), "Take the photo from straight above, in daylight, with all four black squares in it.", font=f, fill=(90, 130, 190), anchor="mm")
    for n, c in enumerate(CHARS):
        x, y = box(n); d.rectangle([x, y, x + CELL - 1, y + CELL - 1], outline=BLUE, width=3); d.text((x + 14, y + 8), c, font=f, fill=BLUE)
        for g in (BASE, CAP): d.line([x + 12, y + g, x + CELL - 12, y + g], fill=BLUE, width=2)
    return im

def flat_ink(im):
    """Ink 255 on paper 0, whatever the light: each point against the paper round it. The blue lines are too pale to count."""
    g = im.convert("L"); small = g.resize((max(1, g.width // 16), max(1, g.height // 16)), Image.BILINEAR)
    paper = small.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(4)).resize(g.size, Image.BILINEAR)
    return ImageChops.subtract(paper, g).point(lambda v: max(0, min(255, (v - 70) * 4)))

def corners(ink):
    """The four black squares: in each corner of the photo the solid blob nearest to it."""
    k = max(ink.size) / 800; s = ink.resize((round(ink.width / k), round(ink.height / k)), Image.BOX).point(lambda v: 255 if v > 128 else 0); px = s.load(); found = []
    for y in range(s.height):
        for x in range(s.width):
            if px[x, y] != 255: continue
            stack, pts = [(x, y)], []; px[x, y] = 1
            while stack:
                a, b = stack.pop(); pts.append((a, b))
                for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                    if 0 <= q[0] < s.width and 0 <= q[1] < s.height and px[q] == 255: px[q] = 1; stack.append(q)
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]; bw, bh = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
            if len(pts) >= 60 and len(pts) > .7 * bw * bh and .6 < bw / bh < 1.7: found.append((sum(xs) / len(xs) * k + k / 2, sum(ys) / len(ys) * k + k / 2))
    if len(found) < 4: sys.exit("The four black corner squares are not all in the picture.")
    ends = ((0, 0), (ink.width, 0), (ink.width, ink.height), (0, ink.height))
    return [min(found, key=lambda p: (p[0] - e[0]) ** 2 + (p[1] - e[1]) ** 2) for e in ends]

def outlines(im):
    """Closed lines round the ink (marching squares at half ink), ink on the right: holes run the other way round."""
    w, h = im.size; v = im.tobytes(); step = {}
    def cut(x0, y0, x1, y1): a, b = v[y0 * w + x0], v[y1 * w + x1]; t = (127.5 - a) / (b - a); return (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
    for y in range(h - 1):
        for x in range(w - 1):
            c = (v[y * w + x] > 127) | (v[y * w + x + 1] > 127) << 1 | (v[(y + 1) * w + x + 1] > 127) << 2 | (v[(y + 1) * w + x] > 127) << 3
            if c in (0, 15): continue
            e = {"t": lambda: cut(x, y, x + 1, y), "r": lambda: cut(x + 1, y, x + 1, y + 1), "b": lambda: cut(x, y + 1, x + 1, y + 1), "l": lambda: cut(x, y, x, y + 1)}
            for a, b in {1: ("tl",), 2: ("rt",), 3: ("rl",), 4: ("br",), 5: ("tl", "br"), 6: ("bt",), 7: ("bl",), 8: ("lb",), 9: ("tb",), 10: ("rt", "lb"), 11: ("rb",), 12: ("lr",), 13: ("tr",), 14: ("lt",)}[c]: step[e[a]()] = e[b]()
    loops = []
    while step:
        p, q = step.popitem(); loop = [p]
        while q in step: loop.append(q); q = step.pop(q)
        loops.append(loop)
    return loops

def simple(pts, eps):
    """Douglas-Peucker on a closed line."""
    def cut(a, b):
        (x0, y0), (x1, y1) = pts[a], pts[b % len(pts)]; d = max(1e-9, ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** .5); far, at = 0, None
        for i in range(a + 1, b):
            k = abs((x1 - x0) * (y0 - pts[i][1]) - (x0 - pts[i][0]) * (y1 - y0)) / d
            if k > far: far, at = k, i
        return cut(a, at) + cut(at, b) if far > eps else [pts[a]]
    return cut(0, len(pts) // 2) + cut(len(pts) // 2, len(pts))

def read(photo):
    """{character: (outlines in font units, width)}"""
    im = ImageOps.exif_transpose(Image.open(photo)).convert("RGB"); at = corners(flat_ink(im)); out = {}
    ink = flat_ink(im.transform((W, H), Image.PERSPECTIVE, _coeffs(MARKS, at), Image.BICUBIC)).filter(ImageFilter.GaussianBlur(1.6))
    for n, c in enumerate(CHARS):
        x, y = box(n); cell = ink.crop((x + 8, y + 8, x + CELL - 8, y + CELL - 8)); ImageDraw.Draw(cell).rectangle([0, 0, 50, 54], fill=0)   # the printed little letter
        cell = ImageOps.expand(cell, 1, 0); loops = [l for l in outlines(cell) if abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(l, l[1:] + l[:1]))) > 120]   # specks out
        if not loops: print("empty box:", c); continue
        left, right = min(p[0] for l in loops for p in l), max(p[0] for l in loops for p in l)
        out[c] = ([[(round((px - left) * UNIT) + 40, round((BASE - 7 - py) * UNIT)) for px, py in simple(l, 0.7)] for l in loops], round((right - left) * UNIT) + 80)
    return out

def ttf(glyphs):
    """A plain TrueType file: straight pieces only, short enough to look round."""
    chars = {" ": ([], 300), **glyphs}
    for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
        if c in glyphs: chars[c.lower()] = ([[(round(x * SMALL), round(y * SMALL)) for x, y in l] for l in glyphs[c][0]], round(glyphs[c][1] * SMALL))
    if "'" in glyphs: chars["\u2019"] = glyphs["'"]
    order = sorted(chars); shapes = [([], 500)] + [chars[c] for c in order]; glyf, loca, hmtx, most = b"", [0], b"", [0, 0]
    for loops, wide in shapes:
        pts = [p for l in loops for p in l]; data = b""
        if pts:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]; most = [max(most[0], len(pts)), max(most[1], len(loops))]
            data = struct.pack(">5h", len(loops), min(xs), min(ys), max(xs), max(ys)); end = -1
            for l in loops: end += len(l); data += struct.pack(">H", end)
            data += struct.pack(">H", 0) + b"\1" * len(pts)
            for v in (xs, ys): data += b"".join(struct.pack(">h", b - a) for a, b in zip([0] + v, v))
            data += b"\0" * (-len(data) % 4)
        glyf += data; loca.append(len(glyf)); hmtx += struct.pack(">Hh", wide, min((p[0] for p in pts), default=0))
    n = len(shapes); codes = [ord(c) for c in order] + [0xFFFF]; k = len(codes); p2 = 1 << (k.bit_length() - 1); everything = [p for s in shapes for l in s[0] for p in l]
    box4 = min(p[0] for p in everything), min(p[1] for p in everything), max(p[0] for p in everything), max(p[1] for p in everything); widest = max(s[1] for s in shapes)
    sub = struct.pack(">7H", 4, 16 + 8 * k, 0, 2 * k, 2 * p2, p2.bit_length() - 1, 2 * (k - p2)) + struct.pack(">%dH" % k, *codes) + b"\0\0" + struct.pack(">%dH" % k, *codes) \
        + struct.pack(">%dH" % k, *[(g + 1 - u) % 65536 for g, u in enumerate(codes[:-1])], 1) + b"\0\0" * k
    names = {1: "Count Shadow", 2: "Regular", 3: "Count Shadow 1", 4: "Count Shadow", 6: "CountShadow"}; text, recs = b"", b""
    for i, s in names.items(): s = s.encode("utf-16-be"); recs += struct.pack(">6H", 3, 1, 0x409, i, len(s), len(text)); text += s
    tables = {
        b"OS/2": struct.pack(">HhHHH11h10B4L4sHHHhhhHHLLhhHHH", 4, 500, 700, 5, 0, 650, 600, 0, 75, 650, 600, 0, 350, 50, 260, 0, *[0] * 10, 1, 0, 0, 0, b"SHDW", 64, 32, codes[-2], 900, -250, 0, 950, 300, 1, 0, 560, 700, 0, 32, 0),
        b"cmap": struct.pack(">HHHHL", 0, 1, 3, 1, 12) + sub, b"glyf": glyf,
        b"head": struct.pack(">LLLLHHqq4hHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, 1000, 0, 0, *box4, 0, 8, 2, 1, 0),
        b"hhea": struct.pack(">LhhhH11hH", 0x10000, 900, -250, 0, widest, box4[0], 0, box4[2], 1, 0, 0, 0, 0, 0, 0, 0, n),
        b"hmtx": hmtx, b"loca": struct.pack(">%dL" % (n + 1), *loca), b"maxp": struct.pack(">LHHHHHHHHHHHHHH", 0x10000, n, most[0], most[1], 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
        b"name": struct.pack(">HHH", 0, len(names), 6 + 12 * len(names)) + recs + text, b"post": struct.pack(">LLhhLLLLL", 0x30000, 0, -100, 50, 0, 0, 0, 0, 0)}
    def total(b): b += b"\0" * (-len(b) % 4); return sum(struct.unpack(">%dL" % (len(b) // 4), b)) & 0xFFFFFFFF
    m = len(tables); q = 1 << (m.bit_length() - 1); head = struct.pack(">LHHHH", 0x10000, m, q * 16, q.bit_length() - 1, (m - q) * 16); body, at = b"", 12 + 16 * m
    for tag in sorted(tables): t = tables[tag]; head += tag + struct.pack(">LLL", total(t), at + len(body), len(t)); body += t + b"\0" * (-len(t) % 4)
    font = head + body; where = font.index(struct.pack(">LL", 0, 0x5F0F3CF5))
    return font[:where] + struct.pack(">L", (0xB1B0AFBA - total(font)) & 0xFFFFFFFF) + font[where + 4:]

if __name__ == "__main__":
    if sys.argv[1:] == ["sheet"]: sheet().save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "letters_sheet.png"), dpi=(300, 300), optimize=True)
    elif len(sys.argv) in (3, 4) and sys.argv[1] == "font":
        got = read(sys.argv[2]); out = sys.argv[3] if len(sys.argv) == 4 else OUT
        open(out, "wb").write(ttf(got)); print("%d of %d letters -> %s" % (len(got), len(CHARS), out))
    else: sys.exit(__doc__)
