"""The two buttons above the map's sheet and what they open: his wardrobe with a hanger for each cape, and Tonight's Hunt (see brush.py)."""
from PIL import ImageChops
import icons as I
from brush import INK, Icon, scaled, tint
from extras import letters
from icons import BONE, CRIMSON, GOLD, STONE_D
from street import CLOTH, PAPER, WOOD, cape

# cloth, trim, clasp: as the materials cape_*.tres paint them on him
CAPES = {"violet": (CLOTH, CRIMSON, GOLD), "wine": ((112, 14, 36), (222, 158, 62), (250, 226, 160)), "black": ((32, 27, 42), (226, 214, 196), CRIMSON), "gold": ((216, 146, 44), (88, 42, 118), (150, 84, 196)),
         "silver": ((170, 184, 226), (62, 52, 132), (244, 244, 255))}

def on_hanger(cloth, trim, clasp):
    i = Icon(300, 452, seed=263)
    i.fill(i.line([(150, 96), (150, 62), (166, 50), (172, 34), (163, 18), (148, 12), (134, 19), (130, 32)], 8), STONE_D, 3, light=.8, outline=3)
    i.fill(i.poly([(150, 66), (178, 78), (232, 98), (226, 112), (74, 112), (68, 98), (122, 78)]), WOOD, 7, outline=3.4)
    i.paste(cape(cloth, trim, clasp, False), 0, 62); return i.done()

def hangers(): return {n: scaled(on_hanger(*c), .7) for n, c in CAPES.items()}

def coin(seed):
    """The parchment coin of the sound and settings buttons."""
    i = Icon(200, seed=seed); i.fill(i.ellipse(100, 100, 94), (92, 54, 44), 8, outline=3.4); i.fill(i.ellipse(100, 100, 82), (230, 180, 128), 12, light=.4, dark=.35, outline=1.8); return i

def wardrobe_button():
    i = coin(269); c = scaled(on_hanger(*CAPES["violet"]), .36); i.paste(c, 100 - c.width / 2, 16); return i.done()

def new_mark():
    """Something new behind this button."""
    i = Icon(72, seed=271); i.fill(i.ellipse(36, 36, 31), GOLD, 5, outline=3); i.fill(i.ellipse(36, 36, 24), (186, 26, 40), 6, light=.6, outline=1.6)
    m, w = letters(i, "!", 0, 50, 40); i.flat(ImageChops.offset(m, int((36 - w / 2) * 4), 0), (255, 240, 206)); return i.done()

def paper(w, h, seed):
    """A torn sheet of parchment on one nail."""
    i = Icon(w, h, seed=seed); x, y = w - 7, h - 7
    i.fill(i.poly([(8, 13), (w * .3, 8), (w * .62, 14), (x, 9), (x - 3, h * .3), (x + 2, h * .62), (x - 3, y), (w * .7, y - 5), (w * .42, y + 1), (w * .2, y - 6), (6, y - 1), (10, h * .66), (5, h * .34)], wobble=1), PAPER, 8, light=.4, dark=.35, outline=3.4)
    return i

def nail(i, x): i.fill(i.ellipse(x, 17, 6), STONE_D, 3, light=.8, outline=2)

RULE_INK = (74, 26, 34)

def rule_signs():
    """Tonight's rule as a print on parchment: the goals' signs in brown ink, what is forbidden struck out in blood red."""
    out = {}
    for name, shape, struck in (("turns", I._sun, False), ("seen", I._eye, True), ("hide", I._barrel, True), ("ring", I._flame, True)):
        i = paper(132, 140, 281); s = scaled(tint(I._sign(shape), RULE_INK, 1), .9 if struck else .84); i.paste(s, 66 - s.width / 2, 34 if struck else 26)
        if struck: i.fill(i.poly([(17, 118), (23, 111), (64, 75), (108, 32), (115, 29), (112, 37), (70, 82), (31, 119), (22, 123)], wobble=.7), (196, 28, 42), 4, light=.6, outline=2.2)
        else:                                                                                                        # one turn less
            m, w = letters(i, "-1", 0, 126, 46, 1); i.fill(ImageChops.offset(m, int((100 - w / 2) * 4), 0), (196, 28, 42), 4, light=.6, outline=3)
        nail(i, 66); out[name] = i.done()
    return out

def notice():
    """The hunt's button on the map: a notice nailed up, tonight's moon and a bat on it."""
    i = paper(176, 200, 283); i.fill(i.ellipse(88, 88, 50), (150, 30, 40), 9, light=.6, outline=3.2)
    i.fill(i.poly([(108, 48), (124, 66), (130, 90), (120, 114), (98, 128), (112, 108), (117, 86), (113, 64)]), (214, 96, 76), 4, light=.4, outline=0)
    b = scaled(tint(I._sign(I._bat), INK, 1), 1.24); i.paste(b, 88 - b.width / 2, 88 - b.height / 2 + 4)
    for y, x0, x1 in ((156, 36, 140), (174, 50, 126)): i.flat(i.line([(x0, y), ((x0 + x1) / 2, y + 2), (x1, y - 1)], 5), RULE_INK, .85)
    nail(i, 88); return i.done()

def candles():
    """One of the seven candles, lit and not lit yet."""
    out = {}
    for name in ("lit", "out"):
        lit = name == "lit"; i = Icon(96, 160, seed=293); WAX = (240, 218, 176) if lit else (112, 98, 128)
        if lit: i.glow(48, 45, 40, (255, 170, 66), .8)
        i.fill(i.poly([(20, 136), (76, 136), (86, 144), (80, 154), (16, 154), (10, 144)]), (150, 100, 52) if lit else (84, 66, 88), 5, outline=3)                          # its dish
        i.fill(i.poly([(31, 74), (40, 68), (56, 68), (65, 74), (66, 96), (64, 116), (65, 140), (48, 144), (31, 140), (32, 112), (30, 94)]), WAX, 9, light=.6, outline=3.2)
        i.fill(i.poly([(56, 74), (65, 76), (68, 92), (64, 106), (59, 96)]), WAX, 3, light=.7, outline=1.8)                                                          # a run of wax
        i.flat(i.line([(48, 72), (49, 58)], 3.6), INK)
        if lit:
            i.fill(i.poly([(49, 8), (58, 26), (65, 44), (60, 60), (48, 66), (37, 60), (33, 45), (40, 28)]), (255, 150, 44), 7, light=.5, outline=2.6)
            i.flat(i.poly([(49, 28), (55, 42), (56, 53), (48, 60), (41, 53), (42, 42)]), (255, 240, 170), .95, .6)
        out[name] = i.done()
    return out
