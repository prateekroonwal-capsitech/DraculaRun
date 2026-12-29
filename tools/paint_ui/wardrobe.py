"""His wardrobe: its button on the map and a hanger for each cape (see brush.py)."""
from PIL import ImageChops
from brush import Icon, scaled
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
