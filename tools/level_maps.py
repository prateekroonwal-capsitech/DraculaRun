"""Shadow Run levels as street layouts: the single source for the top-down maps AND the built scenes.
    python tools/level_maps.py            -> design/level-maps/level_maps.html (prints route lengths)
    python tools/make_level.py 4 5 ...    -> game/scenes/gameplay/shadow_run/levels/<node>.tscn
Coordinates are game metres: x east (right), z north is NEGATIVE (up the screen).
Streets are rectangles; the rest of the frame is built up. frontage() lines every street edge with
houses (the shade casters); blocks() covers the built area with a few solid boxes, so block interiors
cost no draw calls and no shade rays (phones). The map draws exactly what the build places."""
import math, os, random

T, V = "town", "village"   # Act I old town (cobbles, tall houses) / Act II village (dirt lanes, cottages)
ACT1 = dict(kicker="ACT I", title="The Old Town", art="act1_old_town.svg",
            text="The Order of the Dawn has built a machine that holds the sun in the sky. Evening, forever.\n"
                 "Dracula stole its steering key. Now the sun goes where he points it, more or less.")
ACT2 = dict(kicker="ACT II", title="The Village", art="act2_village.svg",
            text="The Order's bell towers ring the sun back into place, and the villagers walk the lanes with lanterns.\n"
                 "They are frightened, not wicked. Best not to be seen.")
RED = dict(tunic_color="Color(0.62, 0.16, 0.12, 1)", cap_color="Color(0.36, 0.1, 0.08, 1)")
BLUE = dict(tunic_color="Color(0.18, 0.3, 0.55, 1)", cap_color="Color(0.12, 0.16, 0.3, 1)")
GREEN = dict(tunic_color="Color(0.24, 0.42, 0.2, 1)", cap_color="Color(0.2, 0.26, 0.14, 1)")
BROWN = dict(tunic_color="Color(0.5, 0.3, 0.14, 1)", cap_color="Color(0.3, 0.2, 0.1, 1)")

def vill(path, colors, wait=2.5, speed=1.1, vision=4.5, offset=0):
    name = "Villager" + {id(RED): "Red", id(BLUE): "Blue", id(GREEN): "Green", id(BROWN): "Brown"}[id(colors)]
    return dict(name=name, path=path, set=dict(patrol_mode=1, wait_time=wait, walk_speed=speed, start_time_offset=offset,
                                    vision_range=vision, lantern_spot_radius=1.0, **colors))

LEVELS = [
    dict(num=1, node="Level01", title="The Gargoyle's Watch", act="Act I · old town", style=T, story=ACT1,
         frame=(-12, -38, 12, 6),
         streets=[("Gargoyle Street", -8, -20, -1, 6), ("", -8, -26, 6, -20), ("Crypt Steps", -1, -38, 6, -20)],
         props=[("statue", 4, -30), ("lamp", -1.5, -8)],
         start=(-1.5, -1), goal=(2.5, -36),
         route=[(-1.5, -1), (-4.5, -23), (2.5, -23), (2.5, -35.5)],
         sun=dict(sun_start_azimuth=70, sun_start_elevation=60), par=1, hint="Turn the sun to move the shadows.", hands_on=True,
         sun_note="player: az -80..80, height 15..65",
         notes=["The first street: up Gargoyle Street, one dog-leg to the right, up the Crypt Steps.",
                "Tall houses on both sides: turning the sun swings their shadows across the street."]),

    dict(num=2, node="Level02", title="Chapel Crossing", act="Act I · old town", style=T,
         frame=(-13, -42, 13, 6),
         streets=[("Church Street", -3, -10, 3, 6), ("Chapel Square", -11, -36, 11, -10), ("", -11, -42, -5, -36)],
         specials=[("chapel", 0, -23)],
         props=[("tree", 7, -16), ("tree", -7.5, -30), ("lamp", 2.5, -4), ("statue", 7.5, -30)],
         start=(-0.2, -1.5), goal=(-8, -40),
         route=[(-0.2, -1.5), (0, -10), (-5, -13), (-5, -34), (-8, -37), (-8, -39.5)],
         alt=[[(0, -10), (5, -13), (5, -34.5), (-4, -36)]],
         sun=dict(sun_start_azimuth=0, sun_start_elevation=45, azimuth_min=-45, azimuth_max=45, elevation_min=40, elevation_max=65), par=1, hint="Two ways around the chapel.",
         sun_note="player: az -45..45, height 40..65",
         notes=["Church Street opens into a square with the chapel in the middle: go round it left or right.",
                "The crypt lane leaves the square's top-left corner."]),

    dict(num=3, node="Level03", title="The Wagon Gate", act="Act I · old town", style=T,
         frame=(-13, -38, 13, 6),
         streets=[("Wagon Road", 2, -10, 9, 6), ("", -11, -16, 9, -10), ("Gate Lane", -11, -38, 1, -16)],
         specials=[("arch", -5, -27)],
         props=[("wagon", -8, -21), ("cart", 6.6, -3.5), ("lamp", 8.5, 1), ("tree", -1, -33)],
         start=(6.6, -1.4), goal=(-5, -36),
         route=[(6.6, -1.4), (5.5, -13), (-5, -13), (-5, -35.5)],
         sun=dict(sun_start_azimuth=-12.5, sun_start_elevation=35, azimuth_min=-80, azimuth_max=-10, elevation_min=35, elevation_max=65), par=2,
         hint="The gate is narrow. The wagon is wide.", sun_note="player: az -80..-10 (evening sun in the west), height 35..65",
         notes=["Wagon Road turns left into Gate Lane, which passes under a stone arch to the crypt.",
                "The sun stays high here: the covered wagon's shadow is the way through the gate."]),

    dict(num=4, node="Level06", title="Rooftop Gaps", act="Act I · old town", style=T,
         frame=(-15, -38, 14, 6),
         streets=[("Tanner's Row", -11, -8, -5, 6), ("Cross Lane", -11, -13, 6, -8), ("Colonnade", 1, -27, 6, -8),
                  ("Crypt Yard", -10, -36, 6, -24), ("", 6, -21, 11, -17)],
         props=[("pillar", 3.5, z) for z in (-14.5, -17, -19.5, -22)] + [("tree", -8, -27), ("statue", 2, -31), ("lamp", -5.5, -3)],
         bat=(5, -28), start=(-10.5, -2), goal=(-4, -33),
         route=[(-10.5, -2), (-8, -10.5), (3.5, -10.5), (3.5, -25.5), (-4, -28.5), (-4, -32.5)],
         sun=dict(sun_start_azimuth=-40, sun_start_elevation=50, azimuth_min=-75, azimuth_max=75, elevation_min=45, elevation_max=65),
         par=2, hint="A narrow strip of sun can be hopped.", sun_note="player: az -75..75, height 45..65",
         notes=["The street turns twice: up Tanner's Row, right along Cross Lane, up the Colonnade, left into the Crypt Yard.",
                "The Colonnade teaches the hop: its pillars cast stepping-stone shadows with thin strips of sun between them.",
                "A dead-end alley off the Colonnade hides the lost bat."]),

    dict(num=5, node="Level07", title="Market Square", act="Act I finale · old town", style=T,
         frame=(-15, -48, 15, 6),
         streets=[("Bakers' Street", -3, -8, 3, 6), ("Market Square", -12, -32, 12, -8), ("Chapel Lane", -12, -48, -6, -32)],
         specials=[("hall", -3, -27, 3, -11, "market hall"), ("arcade", -12, -26, -8.5, -12, "arcade")],
         props=[("tree", 7, -12), ("statue", 9.5, -17), ("tree", 7, -22), ("well", 0, -29.5), ("wagon", 9.5, -27), ("lamp", 2.5, -2)],
         bat=(-13, -40), start=(4.4, -0.6), goal=(-9, -46),
         route=[(4.4, -0.6), (0, -8.5), (-6, -11), (-6, -28), (-9, -32), (-9, -45.5)],
         alt=[[(0, -8.5), (6, -11), (6, -28), (2, -30.5), (-6, -30.5)]],
         sun=dict(sun_start_azimuth=-15, sun_start_elevation=35, azimuth_min=-45, azimuth_max=45, elevation_min=35, elevation_max=70), par=1,
         hint="Two ways through the market. Choose your shadows.", sun_note="player: az -45..45, height 35..70",
         notes=["A narrow street opens into the square; the market hall splits it into two ways that meet again at the well.",
                "West way: shade under the arcade. East way: trees and the statue.",
                "Chapel Lane turns off the top-left corner to the crypt. The bat hides in the corner behind the wagon."]),

    dict(num=6, node="Level04", title="Village Edge", act="Act II · village", style=V, story=ACT2,
         frame=(-12, -46, 12, 6),
         streets=[("Edge Lane", -8, -20, -2, 6), ("", -8, -26, 8, -20), ("Mill Lane", 2, -46, 8, -20)],
         props=[("lamp", -2.5, -6), ("tree", -6, -24), ("well", 6.5, -23.5)],
         hides=[("haystack", 6.8, -30, 5)],
         villagers=[vill([(2.8, -34), (7.2, -34)], RED, wait=2.5, speed=1.2)],
         bat=(-6.5, -16), start=(-5, -1), goal=(5, -43),
         route=[(-5, -1), (-5, -23), (5, -23), (5, -42.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=28, azimuth_min=-70, azimuth_max=70, elevation_min=20, elevation_max=40),
         par=2, hint="Tap the haystack to hide from the villager.",
         tutorial=["A villager crosses the street. The cone on the ground shows where he looks.", "Tap the haystack to hide. Push the stick to step out."],
         tutorial_time=4.5, sun_note="player: az -70..70, height 20..40",
         notes=["Edge Lane bends right past the well and up Mill Lane.",
                "One villager walks across Mill Lane and back: hide in the haystack while he looks your way."]),

    dict(num=7, node="Level08", title="Lantern Lane", act="Act II · village", style=V,
         frame=(-14, -40, 11, 6),
         streets=[("Lantern Lane", -9, -10, -4, 6), ("", -9, -15, 5, -10), ("", 0, -23, 5, -10), ("", -9, -28, 5, -23),
                  ("", -9, -40, -4, -23), ("Chapel Yard", -13, -40, 0, -33), ("", -13, -8, -9, -4), ("", 5, -20, 9, -16), ("", 5, -28, 9, -24)],
         props=[("lamp", -4.5, -2), ("lamp", 4.5, -14), ("lamp", 0.5, -20), ("lamp", -8.5, -31), ("tree", -11, -38), ("tree", -2, -36)],
         hides=[("crates", -11, -6), ("cart", 7, -18), ("crates", -2, -15), ("barrels", -0.2, -19.5), ("haystack", -9.5, -27), ("barrels", -3.5, -34)],
         villagers=[vill([(-6.5, -8), (-6.5, -12.5), (2.5, -12.5), (2.5, -25.5), (-6.5, -25.5), (-6.5, -32)], BROWN, wait=2, speed=0.9)],
         bat=(7.5, -26), start=(-6.5, -1), goal=(-6.5, -37.5),
         route=[(-6.5, -1), (-6.5, -12.5), (2.5, -12.5), (2.5, -25.5), (-6.5, -25.5), (-6.5, -37)],
         sun=dict(sun_start_azimuth=-40, sun_start_elevation=30, azimuth_min=-70, azimuth_max=70, elevation_min=20, elevation_max=50),
         par=1, hint="Walk in his shadow, behind his back.",
         tutorial=["Villagers cast shade too. Walk in his shadow, behind his back.", "If he turns around, duck into a nook: the cart or the crates."],
         sun_note="player: az -70..70, height 20..50",
         notes=["Lantern Lane winds like an S between cottages: up, right, up, left, up into the chapel yard.",
                "One villager walks the whole S and back. His own shadow is shade: follow behind his back.",
                "When he turns, duck into a nook: crates by the first bend, the cart by the second. The bat sits in a garden nook."]),

    dict(num=8, node="Level05", title="Village Watch", act="Act II · village", style=V,
         frame=(-13, -56, 13, 6),
         streets=[("", -9, -12, -3, 6), ("Well Square", -12, -30, 10, -12), ("North Lane", 3, -56, 9, -30), ("", -12, -36, -7, -30)],
         props=[("well", -2, -24), ("tree", -10, -14), ("tree", 8, -14.5), ("lamp", -3.5, -6), ("lamp", 3.5, -40)],
         hides=[("haystack", -7, -13.5), ("barrels", -10.5, -21), ("cart", 8, -27), ("crates", 8.8, -38), ("barrels", 8.8, -50.5)],
         villagers=[vill([(-8, -21), (7, -21)], RED, wait=2.5), vill([(6, -35), (6, -50)], BLUE, wait=3, speed=1.0)],
         bat=(-9.5, -34), start=(-6, -1), goal=(6, -54),
         route=[(-6, -1), (-6, -14), (6, -28), (6, -53.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=25, azimuth_min=-70, azimuth_max=70, elevation_min=18, elevation_max=40, min_sun_adjustments=1),
         extra=dict(auto_sun="true", auto_sun_keys="PackedVector2Array(-45, 25, -15, 20.4, 60, 18, -17.5, 18)", auto_sun_first_hold_bonus="16.0"),
         par=0, hint="The sun moves by itself here: watch the countdown and hide in time.",
         tutorial=["The sun moves on its own here. The chained dial counts down to its next move.",
                   "Before it moves, find shade that lasts, or hide in a haystack, cart, crates or barrels."],
         sun_note="automatic: moves on its own on a loop",
         notes=["A lane opens into Well Square; one watchman walks across the square, a second walks North Lane.",
                "The sun moves by itself: plan each dash between hides. The bat is in a dead-end off the square."]),

    dict(num=9, node="Level09", title="Two Watchmen", act="Act II · village", style=V,
         frame=(-16, -44, 14, 6),
         streets=[("Village Green", -9, -5, 9, 6), ("High Lane", -11, -30, -6, -5), ("Low Lane", 6, -30, 11, -5),
                  ("", -6, -15, 6, -13), ("", -6, -24, 6, -22), ("Crossroads", -11, -35, 11, -30), ("Inn Yard", 5, -44, 11, -35),
                  ("", -16, -21, -11, -17)],
         props=[("tree", -5, -1), ("tree", -2, 5), ("well", 0, -32.5), ("lamp", -6.5, -10), ("lamp", 6.5, -26)],
         hides=[("barrels", -6, 3), ("haystack", -10, -20), ("crates", 10.5, -24), ("barrels", 10.5, -17), ("haystack", 11.3, -11), ("barrels", 10.3, -31.5), ("cart", -8, -33), ("crates", 6, -33)],
         villagers=[vill([(-8.5, -8), (-8.5, -28)], RED, wait=2), vill([(0, -23), (8.5, -23), (8.5, -8)], BLUE, wait=2.5)],
         bat=(-9, -11), start=(8, 1), goal=(8.5, -42),
         route=[(8, 1), (-8.5, -5.5), (-8.5, -14), (8.5, -14), (8.5, -41.5)],
         alt=[[(8, 1), (8.5, -5.5), (8.5, -13)]],
         sun=dict(sun_start_azimuth=60, sun_start_elevation=50, azimuth_min=-70, azimuth_max=70, elevation_min=35, elevation_max=60),
         par=2, hint="Two watchmen, two lanes. Cross behind their backs.", sun_note="player: az -70..70, height 35..60",
         notes=["From the green two lanes run north, split by a row of cottages with two narrow alleys between them.",
                "A watchman walks each lane; the Low Lane one steps into the upper alley and back. Slip past while his back is turned.",
                "The lanes meet at the crossroads; the crypt is behind the inn. The bat waits in the High Lane by the first alley."]),

    dict(num=10, node="Level10", title="The Bell Gate", act="Act II finale · village", style=V,
         frame=(-14, -59, 17, 6),
         streets=[("Mill Lane", -12, -10, -6, 6), ("", -12, -15, 9, -10), ("", -3, -28, 13, -15),
                  ("Gate Street", -10, -40, -2, -26), ("", -10, -45, 6, -40), ("", -5.5, -53, 5.5, -45),
                  ("Churchyard", -12, -59, 12, -53), ("", 13, -24, 17, -20)],
         specials=[("tower", 5, -21.5, 3, "Bell Square: bell tower"), ("gatehouse", 0, -49)],
         props=[("well", 10, -17.5), ("lamp", -2.5, -42), ("lamp", 3, -42), ("tree", -9, -56), ("tree", 9, -55.5)],
         hides=[("barrels", -10.5, 2), ("haystack", -11, -13.5), ("crates", 11.5, -26.5), ("cart", -8, -37), ("haystack", 5, -45)],
         villagers=[vill([(-6, -42.5), (4, -42.5)], BROWN, wait=3)],
         bat=(15.5, -22), start=(-9, -1), goal=(0, -57),
         route=[(-9, -1), (-9, -12.5), (-0.5, -12.5), (-0.5, -26), (-6, -30), (-6, -42.5), (0, -44), (0, -56.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=25, azimuth_min=-70, azimuth_max=70, elevation_min=18, elevation_max=40, min_sun_adjustments=1),
         extra=dict(auto_sun="true", auto_sun_keys="PackedVector2Array(-45, 25, 10, 22, 55, 20, -10, 20)", auto_sun_first_hold_bonus="16.0"),
         par=0, hint="The bells move the sun. Hold it once, when it matters.",
         sun_note="automatic: the bells swing the sun round on a loop; Hold the Sun once",
         notes=["Mill Lane turns right into Bell Square. The bell tower runs the sun, and its long shadow sweeps across the square.",
                "Gate Street climbs out of the square's left corner and turns right to the gatehouse.",
                "A villager paces in front of the gate. Four hide spots sit at the turns; the bat is in a dead-end off the square."]),
]
def _widen(s, w):
    """Widen a street rect on its narrow axis around its centre line (squares >= 12 m stay)."""
    name, x0, z0, x1, z1 = s
    if min(x1 - x0, z1 - z0) >= 12: return s
    if x1 - x0 <= z1 - z0: return (name, x0 - w // 2, z0, x1 + w // 2, z1)
    return (name, x0, z0 - w // 2, x1, z1 + w // 2)

for _L in LEVELS:   # levels 1-3 have no side street for the bat: put it off the main route
    _L.setdefault("bat", {1: (2.5, -31), 2: (8, -34.5), 3: (-1, -30)}.get(_L["num"]))
    # wider streets: house shadows then cover strips, not the whole street, so the sun angle matters
    _w = 4 if _L["style"] == T else 2
    _L["streets"] = [_widen(s, _w) for s in _L["streets"]]
    # frame = streets + 5 m of houses on every side but the open bottom (where Dracula enters)
    _L["frame"] = (min(s[1] for s in _L["streets"]) - 5, min(s[2] for s in _L["streets"]) - 5,
                   max(s[3] for s in _L["streets"]) + 5, max(s[4] for s in _L["streets"]))

# ── layout geometry (shared by the map and the build) ───────────────────────────────────
# piece: cells along the street, cells deep, metres along, metres deep, prop axis that runs along the street
PIECES = {"cottage_l": (6, 5, 6.1, 4.5, "x"), "cottage_s": (4, 4, 4.1, 3.7, "x"),
          "facade_short": (8, 3, 8.0, 3.0, "z"), "fence": (2, 1, 2.4, 0.2, "x"), "garden_wall": (2, 1, 2.4, 0.45, "x")}

def route_len(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))

def in_rect(x, z, r):
    return r[0] <= x < r[2] and r[1] <= z < r[3]

def special_rects(L):
    """Solid footprints of the special buildings (x0, z0, x1, z1)."""
    out = []
    for s in L.get("specials", []):
        k = s[0]
        if k == "hall": out.append(s[1:5])
        elif k == "tower": out.append((s[1] - s[3] / 2, s[2] - s[3] / 2, s[1] + s[3] / 2, s[2] + s[3] / 2))
        elif k == "chapel": out.append((s[1] - 1.5, s[2] - 11, s[1] + 1.5, s[2] + 11))
        elif k == "gatehouse": out += [(s[1] - 9.75, s[2] - 4, s[1] - 5.75, s[2] + 4), (s[1] + 5.75, s[2] - 4, s[1] + 9.75, s[2] + 4)]
        elif k == "arch": out += [(s[1] - 5.95, s[2] - 1.25, s[1] - 4.75, s[2] + 1.25), (s[1] + 4.75, s[2] - 1.25, s[1] + 5.95, s[2] + 1.25)]
    return out

def cells(L):
    x0, z0, x1, z1 = L["frame"]
    allc = {(x, z) for x in range(x0, x1) for z in range(z0, z1)}
    street = {c for c in allc if any(in_rect(c[0] + .5, c[1] + .5, s[1:5]) for s in L["streets"])}
    return street, allc - street

def frontage(L):
    """Houses along every street edge: [(piece, cx, cz, yaw_deg, size_x, size_z)]. Seeded, so stable."""
    street, built = cells(L)
    used = set()
    for r in special_rects(L):
        used |= {(x, z) for x in range(math.floor(r[0]), math.ceil(r[2])) for z in range(math.floor(r[1]), math.ceil(r[3]))}
    rnd = random.Random(L["num"] * 31)
    out = []
    for n in ((1, 0), (-1, 0), (0, 1), (0, -1)):            # the street lies at +n from the house
        t = (0, 1) if n[0] else (1, 0)
        lines = {}
        for c in built:
            if (c[0] + n[0], c[1] + n[1]) in street:
                lines.setdefault(c[0] if n[0] else c[1], []).append(c)
        for key in sorted(lines):
            nxt = -10 ** 9
            for c in sorted(lines[key], key=lambda c: c[1] if n[0] else c[0]):
                a0 = c[1] if n[0] else c[0]
                if a0 < nxt or c in used:
                    continue
                if L["style"] == T:   # some low houses and gaps in the rows: lit patches make angles matter
                    order = ["cottage_s", "garden_wall"] if rnd.random() < 0.35 else ["facade_short", "cottage_s", "garden_wall"]
                else:
                    order = ["cottage_l", "cottage_s"] if rnd.random() < 0.5 else ["cottage_s", "cottage_l"]
                    order = (["fence"] if rnd.random() < 0.18 else []) + order + ["fence"]
                for k in order:
                    a, d = PIECES[k][:2]
                    fp = [(c[0] + t[0] * i - n[0] * j, c[1] + t[1] * i - n[1] * j) for i in range(a) for j in range(d)]
                    if all(p in built and p not in used for p in fp):
                        used.update(fp)
                        out.append(_place(k, fp, n))
                        nxt = a0 + a
                        break
    return out

def _place(k, fp, n):
    a, d, sa, sd, axis = PIECES[k]
    xs, zs = [p[0] for p in fp], [p[1] for p in fp]
    off = d / 2 - sd / 2 - 0.1                                 # front face 0.1 m behind the street edge
    cx, cz = (min(xs) + max(xs) + 1) / 2 + n[0] * off, (min(zs) + max(zs) + 1) / 2 + n[1] * off
    yaw = math.degrees(math.atan2(n[0], n[1]) if axis == "x" else math.atan2(-n[1], n[0]))
    sx, sz = (sd, sa) if n[0] else (sa, sd)
    return (k, cx, cz, yaw, sx, sz)

def blocks(L):
    """Greedy rectangle cover of the built cells: the solid boxes of the block interiors."""
    x0, z0, x1, z1 = L["frame"]
    left = set(cells(L)[1])
    out = []
    for z in range(z0, z1):
        for x in range(x0, x1):
            if (x, z) not in left: continue
            w = 1
            while (x + w, z) in left: w += 1
            d = 1
            while all((x + i, z + d) in left for i in range(w)): d += 1
            left -= {(x + i, z + j) for i in range(w) for j in range(d)}
            out.append((x, z, x + w, z + d))
    return out

# ── map drawing ───────────────────────────────────────────────────────────────────────────
S, PAD, TOP = 10, 26, 58          # px per metre, side padding, top band for the title
INK, PAPER = "#3b2a1a", "#f3e7cc"
ST = {T: dict(ground="#a89a82", street="#e4d5b2", roofs=["#7c7a85", "#6f6c78", "#8a6a55"]),
      V: dict(ground="#a9b27e", street="#dcc394", roofs=["#c9a55a", "#b98a4a", "#a5603f"])}

def svg(L):
    x0, z0, x1, z1 = L["frame"]
    st = ST[L["style"]]
    rnd = random.Random(L["num"])
    W, H = (x1 - x0) * S + 2 * PAD, (z1 - z0) * S + TOP + PAD + 34
    P = lambda x, z: ((x - x0) * S + PAD, (z - z0) * S + TOP)
    num = L["num"]
    o = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">' % (W, H, W, H),
         '<defs><filter id="r%d"><feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="2" seed="%d"/>'
         '<feDisplacementMap in="SourceGraphic" scale="3.2"/></filter>'
         '<marker id="a%d" viewBox="0 0 10 10" refX="6" refY="5" markerWidth="5" markerHeight="5" orient="auto-start-reverse">'
         '<path d="M0,0 L10,5 L0,10 z" fill="#7a1f1f"/></marker></defs>' % (num, num, num),
         '<rect width="%d" height="%d" fill="%s"/>' % (W, H, PAPER), '<g filter="url(#r%d)">' % num]
    fx, fz = P(x0, z0)
    o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="%s" stroke="%s" stroke-width="2"/>' % (fx, fz, (x1 - x0) * S, (z1 - z0) * S, st["ground"], INK))
    if L["style"] == V:   # a few garden trees inside the blocks (drawing only)
        for b in blocks(L):
            if (b[2] - b[0]) * (b[3] - b[1]) >= 30 and rnd.random() < 0.7:
                cx, cz = P((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)
                o.append('<circle cx="%g" cy="%g" r="%g" fill="#7f9455" stroke="%s" stroke-width="1"/>' % (cx, cz, 1.2 * S, INK))
    for s in L["streets"]:
        a, b = P(s[1], s[2])
        o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="%s"/>' % (a, b, (s[3] - s[1]) * S, (s[4] - s[2]) * S, st["street"]))
    for k, cx, cz, yaw, sx, sz in frontage(L):
        a, b = P(cx - sx / 2, cz - sz / 2)
        w, d = sx * S, sz * S
        if k in ("fence", "garden_wall"):
            col, sw = ("#6b4a2b", 3) if k == "fence" else ("#77727a", 4.5)
            if w >= d: o.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="%s" stroke-width="%g"/>' % (a, b + d / 2, a + w, b + d / 2, col, sw))
            else: o.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="%s" stroke-width="%g"/>' % (a + w / 2, b, a + w / 2, b + d, col, sw))
            continue
        o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="%s" stroke="%s" stroke-width="1.4"/>' % (a, b, w, d, rnd.choice(st["roofs"]), INK))
        if w >= d: o.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="%s"/>' % (a + 4, b + d / 2, a + w - 4, b + d / 2, INK))
        else: o.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="%s"/>' % (a + w / 2, b + 4, a + w / 2, b + d - 4, INK))
    for s in L.get("specials", []):
        k = s[0]
        if k == "arcade":
            a, b = P(s[1], s[2]); w, d = (s[3] - s[1]) * S, (s[4] - s[2]) * S
            o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="#00000018" stroke="%s" stroke-width="1.5" stroke-dasharray="5 4"/>' % (a, b, w, d, INK))
        elif k == "arch":
            a, b = P(s[1] - 5.95, s[2] - 1.25)
            o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="none" stroke="%s" stroke-width="1.5" stroke-dasharray="5 4"/>' % (a, b, 11.9 * S, 2.5 * S, INK))
        for r in special_rects(dict(specials=[s])):
            a, b = P(r[0], r[1])
            o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="%s" stroke="%s" stroke-width="2"/>' % (a, b, (r[2] - r[0]) * S, (r[3] - r[1]) * S, "#6f6c78" if k in ("tower", "gatehouse", "arch") else "#8a6a55", INK))
        if k == "gatehouse":
            a, b = P(s[1] - 5.75, s[2] - 2)
            o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="none" stroke="%s" stroke-width="1.5" stroke-dasharray="5 4"/>' % (a, b, 11.5 * S, 4 * S, INK))
    for k, x, z in L.get("props", []):
        cx, cz = P(x, z)
        if k == "tree": o.append('<circle cx="%g" cy="%g" r="%g" fill="#5f7a3e" stroke="%s" stroke-width="1.3"/><circle cx="%g" cy="%g" r="%g" fill="#73904c"/>' % (cx, cz, 1.7 * S, INK, cx - 3, cz - 3, .8 * S))
        elif k == "pillar": o.append('<circle cx="%g" cy="%g" r="%g" fill="#8d8a93" stroke="%s" stroke-width="1.5"/>' % (cx, cz, .65 * S, INK))
        elif k == "well": o.append('<circle cx="%g" cy="%g" r="%g" fill="#9a958c" stroke="%s" stroke-width="1.5"/><circle cx="%g" cy="%g" r="%g" fill="#5d86a3"/>' % (cx, cz, .9 * S, INK, cx, cz, .5 * S))
        elif k == "statue": o.append('<rect x="%g" y="%g" width="24" height="24" fill="#a19c92" stroke="%s" stroke-width="1.5"/><circle cx="%g" cy="%g" r="5" fill="%s"/>' % (cx - 12, cz - 12, INK, cx, cz, INK))
        elif k == "wagon": o.append('<rect x="%g" y="%g" width="21" height="44" rx="6" fill="#d8cfb6" stroke="%s" stroke-width="1.5"/>' % (cx - 10.5, cz - 22, INK))
        elif k == "lamp": o.append('<circle cx="%g" cy="%g" r="3.5" fill="#f2c14e" stroke="%s"/>' % (cx, cz, INK))
    o.append('</g>')
    for v in L.get("villagers", []):
        path = v["path"]
        o.append('<polyline points="%s" fill="none" stroke="#c0392b" stroke-width="2.5" stroke-dasharray="2 5" stroke-linecap="round"/>' % " ".join("%g,%g" % P(*p) for p in path))
        cx, cz = P(*path[0])
        o.append('<circle cx="%g" cy="%g" r="7" fill="#c0392b" stroke="%s" stroke-width="1.5"/><circle cx="%g" cy="%g" r="2.5" fill="#f2c14e"/>' % (cx, cz, INK, cx + 4, cz - 4))
    for path in L.get("alt", []):
        o.append('<polyline points="%s" fill="none" stroke="#7a1f1f" stroke-opacity=".55" stroke-width="2.5" stroke-dasharray="7 6" marker-end="url(#a%d)"/>' % (" ".join("%g,%g" % P(*p) for p in path), num))
    o.append('<polyline points="%s" fill="none" stroke="#7a1f1f" stroke-width="3" stroke-dasharray="9 5" stroke-linejoin="round" marker-end="url(#a%d)"/>' % (" ".join("%g,%g" % P(*p) for p in L["route"]), num))
    for h in L.get("hides", []):
        cx, cz = P(h[1], h[2])
        o.append('<rect x="%g" y="%g" width="20" height="20" rx="4" fill="#6b4a2b" stroke="%s" stroke-width="1.5"/><text x="%g" y="%g" font-size="13" font-weight="bold" fill="#f3e7cc" text-anchor="middle">H</text>' % (cx - 10, cz - 10, INK, cx, cz + 5))
    if L.get("bat"):
        bx, bz = P(*L["bat"])
        o.append('<path d="M%g %g q-6 -9 -14 -4 q5 1 4 7 q4 -3 10 -3 q6 0 10 3 q-1 -6 4 -7 q-8 -5 -14 4 z" fill="#4b2a6b" stroke="%s"/>' % (bx, bz, INK))
    sx, sz = P(*L["start"])
    o.append('<circle cx="%g" cy="%g" r="11" fill="#1d1420" stroke="#f3e7cc" stroke-width="2"/><text x="%g" y="%g" font-size="13" font-weight="bold" fill="#f3e7cc" text-anchor="middle">S</text>' % (sx, sz, sx, sz + 5))
    gx, gz = P(*L["goal"])
    o.append('<rect x="%g" y="%g" width="26" height="22" rx="10" fill="#2a2030" stroke="%s" stroke-width="2"/><path d="M%g %g v12 M%g %g h10" stroke="#d9c38a" stroke-width="2.5"/>' % (gx - 13, gz - 11, INK, gx, gz - 7, gx - 5, gz - 3))
    font = 'font-family="Segoe Print, Bradley Hand, Comic Sans MS, cursive" fill="%s"' % INK
    for s in L["streets"]:
        if not s[0]: continue
        cx, cz = P((s[1] + s[3]) / 2, (s[2] + s[4]) / 2)
        rot = -90 if (s[4] - s[2]) > (s[3] - s[1]) * 1.6 else 0
        o.append('<text x="%g" y="%g" font-size="11.5" font-style="italic" %s opacity=".8" text-anchor="middle" transform="rotate(%d %g %g)">%s</text>' % (cx, cz + 4, font, rot, cx, cz, s[0]))
    for s in L.get("specials", []):
        label = {"hall": s[-1] if len(s) > 5 else "", "arcade": s[-1] if len(s) > 5 else "", "tower": s[-1] if len(s) > 4 else "",
                 "chapel": "chapel", "gatehouse": "gatehouse", "arch": "arch"}.get(s[0], "")
        if not label: continue
        if s[0] in ("hall", "arcade"):
            cx, cz = P((s[1] + s[3]) / 2, (s[2] + s[4]) / 2); rot = -90
        elif s[0] == "chapel":
            cx, cz = P(s[1], s[2]); rot = -90
        else:
            cx, cz = P(s[1], s[2] + (s[3] / 2 + 1.4 if s[0] == "tower" else 0)); rot = 0
        o.append('<text x="%g" y="%g" font-size="10.5" %s text-anchor="middle" transform="rotate(%d %g %g)">%s</text>' % (cx, cz + 4, font, rot, cx, cz, label))
    o.append('<text x="%g" y="%g" font-size="12" %s>crypt</text>' % (gx + 16, gz + 4, font))
    o.append('<text x="%d" y="26" font-size="17" font-weight="bold" %s>%d · %s</text>' % (PAD, font, num, L["title"]))
    o.append('<text x="%d" y="44" font-size="11.5" %s>%s · route %.0f m</text>' % (PAD, font, L["act"], route_len(L["route"])))
    yb = H - 22
    o.append('<path d="M%d %d h%d M%d %d v-5 M%d %d v-5" stroke="%s" stroke-width="2"/><text x="%d" y="%d" font-size="10.5" %s>10 m</text>' % (PAD, yb, 10 * S, PAD, yb, PAD + 10 * S, yb, INK, PAD + 10 * S + 6, yb + 4, font))
    o.append('<path d="M%d %d l6 14 l-6 -4 l-6 4 z" fill="%s"/><text x="%d" y="%d" font-size="10.5" %s text-anchor="middle">N · up the screen</text>' % (W - PAD - 50, yb - 14, INK, W - PAD - 50, yb + 12, font))
    o.append('</svg>')
    return "\n".join(o)

LEGEND = """<div class="legend">
<span><b class="sw" style="background:#1d1420;border-radius:50%"></b>S start</span>
<span><b class="sw" style="background:#2a2030;border-radius:6px"></b>crypt (goal)</span>
<span><b class="dash"></b>main route</span>
<span><b class="dash" style="opacity:.55"></b>other way</span>
<span><b class="dot"></b>villager walk</span>
<span><b class="sw" style="background:#6b4a2b;border-radius:3px"></b>H hide spot</span>
<span><b class="sw" style="background:#4b2a6b;border-radius:50%"></b>lost bat</span>
<span><b class="sw" style="background:#f2c14e;border-radius:50%"></b>lamp</span>
<span><b class="fence"></b>garden fence</span>
<span><b class="fence" style="border-top-color:#77727a"></b>stone wall</span>
</div>"""

def page():
    cards = []
    for L in sorted(LEVELS, key=lambda L: L["num"]):
        notes = "".join("<li>%s</li>" % n for n in L["notes"])
        cards.append('<section>%s<ul>%s<li class="sun">Sun: %s</li></ul></section>' % (svg(L), notes, L["sun_note"]))
    return """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Shadow Run: level maps</title>
<style>
body{margin:0;padding:20px;background:#e9dcbc;color:#3b2a1a;font:15px/1.45 Georgia,serif}
h1{font:bold 24px "Segoe Print","Bradley Hand",cursive;margin:0 0 6px}
p.lead{margin:0 0 14px;max-width:900px}
.grid{display:flex;flex-wrap:wrap;gap:22px;align-items:flex-start}
section{background:#f3e7cc;border:2px solid #3b2a1a;border-radius:6px;box-shadow:3px 4px 0 #3b2a1a33;width:min(100%%,360px)}
section svg{display:block;width:100%%;height:auto}
ul{margin:0;padding:8px 14px 12px 28px;font-size:13.5px}
li.sun{list-style:none;margin:6px 0 0 -14px;font-style:italic}
.legend{display:flex;flex-wrap:wrap;gap:14px;margin:0 0 16px;font-size:13.5px}
.sw{display:inline-block;width:13px;height:13px;margin-right:5px;vertical-align:-2px;border:1px solid #3b2a1a}
.dash{display:inline-block;width:26px;margin-right:5px;vertical-align:3px;border-top:3px dashed #7a1f1f}
.dot{display:inline-block;width:26px;margin-right:5px;vertical-align:3px;border-top:3px dotted #c0392b}
.fence{display:inline-block;width:26px;margin-right:5px;vertical-align:3px;border-top:3px solid #6b4a2b}
</style></head><body>
<h1>All ten levels, seen from above</h1>
<p class="lead">North is up the phone screen: Dracula starts at the bottom (S) and the crypt is near the top. Light strips are streets he can walk; houses line every street, and the darker ground behind them is back yards he cannot enter. These are the exact houses the level builder places. The dashed line is the intended route, not shown in the game.</p>
%s<div class="grid">%s</div></body></html>""" % (LEGEND, "\n".join(cards))

if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "design", "level-maps", "level_maps.html")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, "w", encoding="utf-8", newline="\n").write(page())
    for L in sorted(LEVELS, key=lambda L: L["num"]):
        print("%2d %-22s route %5.1f m  houses %3d  blocks %2d" % (L["num"], L["title"], route_len(L["route"]), len(frontage(L)), len(blocks(L))))
    print("wrote", out)
