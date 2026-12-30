"""Shadow Run levels as street layouts: the single source for the top-down maps AND the built scenes.
    python tools/level_maps.py            -> design/level-maps/level_maps.html (prints route lengths)
    python tools/make_level.py 4 5 ...    -> game/scenes/gameplay/shadow_run/levels/<node>.tscn
Coordinates are game metres: x east (right), z north is NEGATIVE (up the screen).
Streets are rectangles; the rest of the frame is built up. frontage() lines every street edge with
houses (the shade casters); blocks() covers the built area with a few solid boxes, so block interiors
cost no draw calls and no shade rays (phones). The map draws exactly what the build places."""
import math, os, random

T, V = "town", "village"   # Act I old town (cobbles, tall houses) / Act II village (dirt lanes, cottages)
ACT1 = dict(kicker="ACT I", title="The Old Town", art="act1_old_town.png",
            text="The Order of the Dawn has built a machine that holds the sun in the sky. Evening, forever.\n"
                 "Dracula stole its steering key. Now the sun goes where he points it, more or less.")
ACT2 = dict(kicker="ACT II", title="The Village", art="act2_village.png",
            text="The Order's bell towers ring the sun back into place, and the villagers walk the lanes with lanterns.\n"
                 "They are frightened, not wicked. Best not to be seen.")
RED = dict(tunic_color="Color(0.72, 0.17, 0.17, 1)", cap_color="Color(0.36, 0.22, 0.33, 1)")
BLUE = dict(tunic_color="Color(0.25, 0.36, 0.68, 1)", cap_color="Color(0.24, 0.22, 0.42, 1)")
GREEN = dict(tunic_color="Color(0.3, 0.5, 0.33, 1)", cap_color="Color(0.24, 0.32, 0.27, 1)")
BROWN = dict(tunic_color="Color(0.5, 0.3, 0.14, 1)", cap_color="Color(0.3, 0.2, 0.1, 1)")

def vill(path, colors, wait=2.5, speed=1.1, vision=4.5, offset=0, **more):
    name = "Villager" + {id(RED): "Red", id(BLUE): "Blue", id(GREEN): "Green", id(BROWN): "Brown"}[id(colors)]
    return dict(name=name, path=path, set=dict(patrol_mode=1, wait_time=wait, walk_speed=speed, start_time_offset=offset,
                                    vision_range=vision, lantern_spot_radius=1.0, **more, **colors))

def row(z, gap):
    """Sunrise run: a field's fence across the road, open on the right (1) or on the left (-1)."""
    return [("fence", gap * x, z) for x in (-6.8, -4.4, -2.0, 0.4, 2.8)]

LEVELS = [
    # Test level (not in the game's catalog): the bite and the sun lock. python tools/make_level.py 0
    dict(num=0, node="LevelLab", title="Bite and Sun Lock", act="Test level", style=T, widen=0,
         streets=[("", -4, -18, 4, 6), ("", -2, -21, 2, -18), ("Yard", -9, -38, 9, -21)],
         props=[("wagon", -0.5, -8), ("statue", 2, -29)],
         hides=[("barrels", -3, -14, 8), ("haystack", 7.8, -23, 8), ("crates", 2.5, -36.8, 8), ("barrels", -8.2, -34, 8)],
         villagers=[vill([(-5, -24), (-5, -33)], RED, wait=2.5, speed=1.0, vision=4)],
         gates=[(0, -19.6, 4, -8, -27)], keys=[(-7, -24)], bat=None,
         start=(-2.5, 2), goal=(-4.5, -35),
         route=[(-2.5, 2), (2, -17), (1.5, -22), (6, -26), (6, -36), (-7, -35), (-7, -24), (-4.5, -35)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=45, azimuth_min=-60, azimuth_max=60, elevation_min=35, elevation_max=60), par=2,
         hint="Sunlight on the crystal opens the gate.", guide=["key", "gate", "bite", "crypt"], sun_note="player: az -60..60, height 35..60",
         notes=["The gate opens only while its crystal is in sunlight.", "The key is on the far side, in shade only when the sun is turned back. One guard watches it: creep up behind him in shade and bite."]),

    dict(num=1, node="Level01", title="The Gargoyle's Watch", act="Act I · old town", style=T, widen=0,
         streets=[("Gargoyle Street", -4, -10, 4, 18), ("", -11, -18, 11, -10), ("West Lane", -11, -34, -4, -18), ("East Lane", 4, -34, 11, -18),
                  ("Key Alley", -18, -30, -11, -23), ("Watch Square", -11, -44, 11, -34), ("Crypt Road", -4, -58, 4, -44), ("", -4, -66, 13, -58),
                  ("Crypt Steps", 5, -78, 13, -66)],
         props=[("gargoyle", 0, -14), ("lamp", -3.5, 4), ("lamp", -3.5, -50), ("tree", 6.5, -42), ("tree", 1, -61)],
         hides=[("crates", -9.8, -32, 8), ("barrels", 9.8, -35.5, 8), ("haystack", 2.8, -49, 8)],
         villagers=[vill([(8, -39), (0, -39), (0, -53)], RED, wait=3, speed=0.9, vision=3.5)],
         keys=[(-16.5, -26)], bat=(10, -27),
         start=(2.5, 14), goal=(9, -75),
         route=[(2.5, 14), (2.5, -11), (-8, -14), (-8, -26), (-16.5, -26), (-8, -27), (-8, -37), (0, -39), (0, -61), (9, -62), (9, -74.5)],
         alt=[[(0, -17), (7.5, -17), (7.5, -34)]],
         sun=dict(sun_start_azimuth=45, sun_start_elevation=50, azimuth_min=-65, azimuth_max=65, elevation_min=34, elevation_max=60), par=3, min_turns=2, hint="The crypt is locked. Find the key.", guide=["key", "crypt"],
         sun_note="player: az -65..65, height 34..60",
         notes=["Easy tutorial. The crypt is locked; the key waits in a quiet alley off West Lane.",
                "The watchman walks the square, then up Crypt Road. His back is turned to one of them at any time: move then, or hide.",
                "Two lanes lead north around the houses; each is in shade at different sun angles."]),

    dict(num=2, node="Level02", title="Chapel Crossing", act="Act I · old town", style=T, widen=0, tall_rows=True,
         streets=[("Church Street", 4, -12, 12, 10), ("Chapel Square", -14, -47, 14, -12), ("East Alley", 14, -35, 23, -27),
                  ("West Alley", -26, -35, -14, -27), ("Crypt Lane", -26, -60, -18, -35)],
         specials=[("chapel", 0, -32)],   # a sundial: nothing else round the square is tall, so its shadow is the only bridge
         gardens=[(-14, -52, 19, -47), (14, -47, 19, -39), (14, -27, 19, -12), (-19, -27, -14, -12)],
         cottages=[(14, -47, 35, -35), (-18, -60, -14, -35), (-40, -27, -14, -7), (14, -27, 40, -7), (-14, -12, 4, -8)],
         props=[("chapel_front", 0, -20.95), ("lamp", 11.5, 2)],
         hides=[("haystack", 5, -30, 8), ("barrels", 12.5, -37, 8)],
         villagers=[vill([(9, -44), (9, -24)], RED, wait=2.5, speed=1.0, vision=4)],
         keys=[(20.5, -32.6), (-7.5, -34)], bat=(-12.8, -44.6),
         start=(5.5, 7), goal=(-22, -57),
         route=[(5.5, 7), (5.5, -12), (1, -20), (4, -26), (14, -31), (20.5, -32.6), (14, -31), (4, -26), (0, -20), (-4, -24), (-7.5, -34), (-14, -31), (-22, -33), (-22, -56.5)],
         sun=dict(sun_start_azimuth=-30, sun_start_elevation=58, azimuth_min=-70, azimuth_max=70, elevation_min=21, elevation_max=60), par=4, min_turns=3,
         hint="The chapel's shadow is your bridge.\nThe lower the sun, the longer the shadow.",
         guide=["key", "bite", "crypt"], sun_note="player: az -70..70, height 21..60",
         notes=["The open square is all light; only a low sun lays the chapel's long shadow over it, and that shadow is his bridge.",
                "Three crossings: from the street to the chapel door; to the key in the east, where the guard walks across the shadow; then he waits at the door while the shadow swings right round him to the west: the second key and the way to the crypt."]),

    dict(num=3, node="Level03", title="The Wagon Gate", act="Act I · old town", style=T, widen=0, tall_rows=True,
         streets=[("Wagon Road", 3, -14, 11, 10), ("Wagon Yard", 3, -30, 27, -14), ("Gate Lane", 19, -54, 27, -30), ("Key Court", 11, -70, 27, -54)],
         props=[("wagon", 6.9, -3), ("garlic_load", 6.9, -3), ("wagon", 23.1, -40), ("garlic_load", 23.1, -40), ("lamp", 10.6, 8), ("statue", 18.5, -59)],
         hides=[("haystack", 9.8, -28.6, 7), ("barrels", 4.2, -18.5, 7), ("crates", 25.6, -18.6, 7)],
         villagers=[vill([(9, -24.5), (23.5, -24.5)], RED, wait=2.5, speed=1.2, vision=4.5)],
         gates=[(7, -9, 8, 10.2, -6.4), (23, -46, 8, 19.8, -43.4)], keys=[(25.6, -27.5), (12, -55.6)], bat=(26, -15.4),
         start=(9.3, 7), goal=(23, -67),
         route=[(9.3, 7), (9, 2), (6.9, 0), (4.4, -2), (4.4, -22), (8, -26.5), (20.5, -28), (20.5, -35), (23, -37), (25.6, -38), (25.6, -27.5), (25.6, -38), (25.6, -62), (22, -66), (12.8, -66), (12.4, -56), (12.8, -65), (23, -66)],
         sun=dict(sun_start_azimuth=30, sun_start_elevation=42, azimuth_min=-60, azimuth_max=60, elevation_min=35, elevation_max=58), par=4, min_turns=3,
         hint="Stand close behind the wagon\nwhile the light swings round.",
         guide=["key", "gate", "crypt"], sun_note="player: az -60..60, height 35..58",
         notes=["One picture, twice: he stands close behind the wagon while the light swings round. Light to the left: crystal 1 lights up, gate 1 opens, the left side is his way through. Light to the right: gate 2, the mirror image.",
                "Key 1 glitters in the sun beside Gate Lane; the light that opens gate 2 puts it in the shade. Key 2 lies in the far corner of the court: only the light from the left covers it, and that shuts gate 2 behind him."]),

    dict(num=4, node="Level06", title="Rooftop Gaps", act="Act I · old town", style=T, widen=0,
         streets=[("Tanner's Row", -14, -12, -6, 8), ("Cross Lane", -14, -20, 10, -12), ("Colonnade", 2, -42, 10, -20), ("", 10, -34, 22, -27),
                  ("Back Lane", -14, -42, -7, -20), ("North Street", -14, -50, 10, -42), ("", -26, -50, -14, -43), ("Crypt Yard", -2, -66, 8, -50)],
         props=[("pillar", 5, z) for z in (-23, -26, -29, -32, -35, -38)] + [("tree", 3, -46), ("statue", -8, -46), ("lamp", -6.8, 0), ("gap_barrel", -3, -21.2)],
         hides=[("barrels", -12.5, -39, 7), ("haystack", 8.5, -44, 7), ("crates", 6.5, -54, 7), ("haystack", -4.5, -45, 7), ("barrels", -12.5, -44.6, 7), ("crates", -12.3, -49.2, 7)],
         villagers=[vill([(-8, -47.5), (6, -47.5)], RED, wait=2, speed=1.2, vision=4.5)],
         gates=[(3, -51, 10, 8.8, -43.5), (10.3, -30.5, 7, 2.8, -24, 90)], keys=[(19, -30.5), (-10.5, -36), (-23, -46.5)], bat=(-25.2, -49.8),
         start=(-12, 4), goal=(3, -63),
         route=[(-12, 4), (-10, -14), (-10.5, -36), (-10, -16), (6, -16), (6, -30), (19, -30.5), (7, -31), (7, -44), (-23, -46.5), (3, -47), (3, -62.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=50, azimuth_min=-60, azimuth_max=60, elevation_min=40, elevation_max=60), par=6, min_turns=5,
         hint="He can cross a narrow strip of sun.", guide=["cross", "key", "crypt"], sun_note="player: az -60..60, height 40..60",
         notes=["Three keys. The Colonnade's pillars cast stepping-stone shadows with thin strips of sun to hop.",
                "The Crypt Yard's gate opens for a crystal in North Street, where the guard walks."]),

    dict(num=5, node="Level07", title="Market Square", act="Act I finale · old town", style=T, widen=0,
         streets=[("Bakers' Street", -4, -12, 4, 10), ("Market Square", -16, -44, 16, -12), ("", -28, -30, -16, -23), ("", 16, -24, 28, -17), ("", 21, -38, 28, -24),
                  ("Chapel Lane", -14, -58, -6, -44), ("", -14, -66, 14, -58), ("Crypt Lane", -2, -80, 6, -66)],
         specials=[("hall", -4, -34, 5, -18, "market hall"), ("arcade", -16, -40, -12.5, -28, "arcade")],
         props=[("tree", 10, -15), ("statue", 11, -22), ("tree", 9, -30), ("wagon", 12.5, -38), ("well", 0, -39), ("tree", -6.5, -14.5), ("tree", -9, -41), ("lamp", 3.5, 0), ("stall_cream", -1.3, -17.25), ("stall_pumpkins", 8.5, -43.25)],
         hides=[("barrels", -14, -15, 7), ("haystack", 14, -27, 7), ("crates", 3, -42, 7), ("barrels", -12.3, -56, 7), ("barrels", -11.5, -23, 7)],
         villagers=[vill([(-8, -22), (-8, -38)], RED, wait=2, speed=1.2, vision=5), vill([(8.5, -40), (8.5, -18)], BLUE, wait=2.5, speed=1.2, vision=5, offset=6)],
         gates=[(-10, -52, 8, 14.5, -42), (16.3, -20.5, 7, -15.2, -18, 90)], keys=[(-25, -26.5), (24.5, -35), (12, -62)], bat=(-15.2, -36.6),
         start=(-2.5, 7), goal=(2, -77),
         route=[(-2.5, 7), (-3, -13), (-14, -20), (-25, -26.5), (-10, -26), (-6, -15), (8, -15), (24, -20), (24.5, -35), (22, -20), (10, -34), (0, -43), (-10, -44), (-10, -60), (12, -62), (2, -62), (2, -76.5)],
         sun=dict(sun_start_azimuth=-50, sun_start_elevation=35, azimuth_min=-60, azimuth_max=60, elevation_min=32, elevation_max=56), par=6, min_turns=5,
         hint="Three keys around the market.\nChoose your order.", guide=["key", "crypt"], sun_note="player: az -60..60, height 32..56",
         notes=["Act I test: three keys in any order, two guards on either side of the market hall.",
                "Chapel Lane's gate opens for the crystal on the far corner of the square."]),

    dict(num=6, node="Level04", title="Village Edge", act="Act II · village", style=V, story=ACT2, widen=0,
         streets=[("Edge Lane", -4, -14, 4, 10), ("The Green", -14, -22, 14, -14), ("Mill Lane", -14, -44, -6, -22), ("Farm Lane", 6, -36, 14, -22),
                  ("Barn Yard", 14, -36, 28, -29), ("Field", -28, -35, -14, -28), ("North Road", -14, -52, 14, -44), ("Crypt Lane", -2, -68, 6, -52)],
         props=[("lamp", 3.5, 2), ("well", 5, -15.6), ("tree", 9, -17), ("lamp", -6.5, -39), ("tree", 4, -47), ("windmill", 0.4, -24.2), ("mill_sails", 0.4, -24.2), ("scarecrow", 4.3, -23)],
         hides=[("haystack", -12.3, -24.5, 5), ("barrels", 12.5, -24, 5), ("crates", -12.5, -50, 5), ("haystack", 4.5, -56, 5), ("haystack", -12.5, -41.5, 5), ("barrels", -4, -51.2, 5), ("barrels", 11.8, -15.6, 5), ("barrels", -8, -15.6, 5), ("crates", -6, -20.8, 5)],
         villagers=[vill([(-11, -18), (11, -18)], RED, wait=2.5, speed=1.2, vision=5), vill([(-9, -48), (9, -48)], BLUE, wait=2, speed=1.2, vision=5, offset=5)],
         gates=[(2, -54, 8, 13.2, -46.5), (14.3, -32.5, 7, 13.2, -25.5, 90)], keys=[(25, -32.5), (-25, -31.5), (12, -49.5)], bat=(-13.6, -14.2),
         start=(-2.5, 7), goal=(2, -65),
         route=[(-2.5, 7), (-2.5, -15), (8, -19), (10, -31), (25, -32.5), (10, -32), (9, -19), (-10, -18), (-10, -31), (-25, -31.5), (-10, -32), (-10, -46), (12, -49.5), (2, -50), (2, -64.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=30, azimuth_min=-60, azimuth_max=60, elevation_min=21, elevation_max=42),
         par=7, min_turns=5, hint="Hiding places only last a few seconds here.", guide=["hide_timer", "key", "crypt"], sun_note="player: az -60..60, height 21..42",
         notes=["Three keys: the barn yard, the field, and the far end of North Road.",
                "Two watchmen who see further. Hiding places run out in 5 seconds.",
                "The crypt lane's gate opens when sunlight reaches the crystal on North Road."]),

    dict(num=7, node="Level08", title="Lantern Lane", act="Act II · village", style=V, widen=0,
         streets=[("Lantern Lane", -9, -10, -1, 10), ("", -9, -18, 13, -10), ("Cooper's Row", 5, -34, 13, -18), ("Cart Nook", 13, -30, 26, -23),
                  ("Long Lane", -13, -42, 13, -34), ("Orchard", -27, -42, -13, -35), ("Upper Lane", -13, -58, -5, -42),
                  ("Chapel Yard", -13, -66, 22, -58), ("Crypt Lane", 1, -80, 9, -66)],
         props=[("lamp", -1.5, -2), ("lamp", 12.5, -14), ("lamp", 5.5, -24), ("lamp", -5.5, -46), ("tree", -3, -35.3), ("tree", 6.5, -36.3), ("tree", -10, -63), ("lamp", 8.5, -70), ("lantern_face", -5, -3), ("lantern_sign", -5, -7), ("lantern_face", -9, -51)],
         hides=[("crates", -7.5, -5, 6), ("cart", 11.3, -32, 6), ("haystack", -11.3, -36, 6), ("barrels", -11.5, -55, 6), ("crates", 10, -64.5, 6), ("crates", 6.3, -27, 6), ("barrels", 4, -40.8, 6), ("crates", -6.2, -50, 6), ("haystack", 6.3, -31.8, 6)],
         villagers=[vill([(-5, -6), (-5, -14), (9, -14), (9, -32)], BROWN, wait=2, speed=1.0, vision=5), vill([(8, -38), (-9, -38), (-9, -56)], RED, wait=2, speed=1.2, vision=5, offset=4)],
         gates=[(-9, -48, 8, 1, -35.6), (13.3, -26.5, 7, 5.8, -22, 90), (-13.3, -38.5, 7, 12.2, -39, 90)], keys=[(23, -26.5), (-24, -38.5), (19, -62)], bat=(-12.6, -65.4),
         start=(-7.5, 7), goal=(5, -77),
         route=[(-7.5, 7), (-6, -13), (9, -14), (9, -26), (23, -26.5), (9, -27), (9, -38), (-12, -38), (-24, -38.5), (-10, -39), (-9, -61), (19, -62), (5, -63), (5, -76.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=30, azimuth_min=-60, azimuth_max=60, elevation_min=24, elevation_max=45),
         par=8, min_turns=6, hint="Walk in his shadow, behind his back.", guide=["shadow_follow", "key", "crypt"],
         sun_note="player: az -60..60, height 24..45",
         notes=["The lane winds like an S to the chapel yard. Two watchmen walk its whole length.",
                "A watchman's own shadow is shade: follow him through the sun, behind his back.",
                "Three keys in three nooks. The Upper Lane's gate opens for the crystal back on Long Lane."]),

    dict(num=8, node="Level05", title="Village Watch", act="Act II · village", style=V, widen=0,
         streets=[("Watch Lane", -10, -12, -2, 10), ("Well Square", -14, -34, 12, -12), ("North Lane", 4, -60, 12, -34), ("", -14, -42, -7, -34),
                  ("Bell Yard", -8, -68, 12, -60), ("Crypt Lane", -8, -80, 0, -68)],
         props=[("well", -2, -24), ("tree", -10, -15), ("tree", 8, -14.5), ("lamp", -2.5, -4), ("lamp", 4.5, -44), ("tree", 2, -62), ("graves", -5.6, -35.3), ("bell_grave", -2.2, -35.2), ("graves", -6.2, -81.8)],
         hides=[("haystack", -8, -2, 12), ("barrels", -12.3, -21, 12), ("cart", 9.8, -22, 12), ("haystack", 1, -32, 12), ("crates", 10.3, -40, 12), ("barrels", 10.3, -52, 12), ("haystack", 10, -62, 12), ("crates", -6.3, -65, 12)],
         villagers=[vill([(-9, -19), (8, -19)], RED, wait=2.5, speed=1.2, vision=5), vill([(8, -37), (8, -55)], BLUE, wait=3, speed=1.1, vision=5), vill([(9, -65), (-4, -65)], GREEN, wait=2.5, speed=1.1, vision=5, offset=4)],
         bat=(-10.5, -39.5), start=(-8.5, 7), goal=(-4, -77),
         route=[(-8.5, 7), (-7, -13), (-11, -22), (1, -30), (8, -35), (8, -62), (-4, -65), (-4, -76.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=25, azimuth_min=-70, azimuth_max=70, elevation_min=18, elevation_max=40, min_sun_adjustments=1),
         extra=dict(auto_sun="true", auto_sun_keys="PackedVector2Array(-45, 25, -15, 20.4, 60, 18, -17.5, 18)", auto_sun_first_hold_bonus="16.0"), guide=["auto"],
         par=0, hint="The sun moves by itself here: watch the countdown and hide in time.",
         tutorial=["The sun moves on its own here. The seal in the corner counts down to its next move.",
                   "Before it moves, find shade that lasts, or hide in a haystack, cart, crates or barrels."],
         sun_note="automatic: moves on its own on a loop",
         notes=["A change of pace: no keys. The sun moves by itself, so every dash is against the clock.",
                "Hiding places mark the stops: plan each dash from one to the next.",
                "Three watchmen: the square, North Lane and the Bell Yard. The bat is in a dead end off the square."]),

    dict(num=9, node="Level09", title="Two Watchmen", act="Act II · village", style=V, widen=0,
         streets=[("Village Green", -13, -8, 13, 10), ("High Lane", -13, -44, -5, -8), ("Low Lane", 5, -44, 13, -8),
                  ("", -5, -21, 5, -14), ("", -5, -36, 5, -29), ("Crossroads", -13, -52, 13, -44), ("Mill Yard", -27, -28, -13, -21),
                  ("Smithy", 13, -38, 27, -31), ("Inn Yard", 13, -52, 27, -45), ("Paddock", -27, -52, -13, -45), ("Crypt Lane", -4, -68, 4, -52)],
         props=[("tree", -8, -2), ("tree", 3, 3), ("well", 0, -48), ("lamp", -5.5, -11), ("lamp", 5.5, -26), ("lamp", 3.5, -58), ("gnome_bridge", 2.6, -37.1), ("gnome", 1.85, -37.1), ("gnome", 3.35, -37.1)],
         hides=[("barrels", -11.3, 5, 6), ("haystack", -11.3, -31, 6), ("crates", 11.5, -17, 6), ("barrels", 11.5, -42, 6), ("cart", -8, -46, 6), ("crates", -2.5, -57, 6), ("barrels", -11.7, -15.5, 6), ("haystack", -11.7, -42.5, 6), ("crates", -11.7, -6.5, 6)],
         villagers=[vill([(-9, -12), (-9, -17.5), (9, -17.5)], RED, wait=2, speed=1.3, vision=5), vill([(0, -32), (9, -32), (9, -11)], BLUE, wait=2, speed=1.3, vision=5, offset=5), vill([(-10, -50), (10, -50)], GREEN, wait=2, speed=1.2, vision=5, offset=3)],
         gates=[(9, -25, 8, 12.2, -12), (0, -54, 8, 12.2, -41), (13.3, -34.5, 7, 5.8, -40, 90), (-13.3, -24.5, 7, -5.8, -10.5, 90)], keys=[(-24, -24.5), (24, -34.5), (24, -48.5), (-24, -48.5)], bat=(9.8, -3),
         start=(-11, 7), goal=(0, -65),
         route=[(-11, 7), (-9, -8), (-9, -24), (-24, -24.5), (-9, -25), (-9, -32), (9, -32), (24, -34.5), (9, -35), (9, -47), (24, -48.5), (9, -48), (-24, -48.5), (0, -50), (0, -64.5)],
         alt=[[(-9, -10), (9, -10), (9, -31)]],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=34, azimuth_min=-60, azimuth_max=60, elevation_min=22, elevation_max=46),
         par=9, min_turns=7, hint="Four keys, four gates.\nWatch which way they face.", guide=["key", "crypt"], sun_note="player: az -60..60, height 22..46",
         notes=["Two lanes run north, joined by two alleys. One watchman walks the lower alley, one the Low Lane; a third sweeps the crossroads.",
                "Four keys, one in every yard. Two of them sit past the crossroads, where all three men can meet you.",
                "Four gates: two yards, the Low Lane, and the crypt lane itself."]),

    dict(num=10, node="Level10", title="The Bell Gate", act="Act II finale · village", style=V, widen=0, castle=True,   # the castle behind it: only here
         streets=[("Mill Lane", -14, -12, -6, 10), ("", -14, -20, 12, -12), ("Bell Square", -8, -44, 16, -20), ("Cooper's Yard", -24, -35, -8, -28),
                  ("Smith's Yard", 16, -31, 30, -24), ("Gate Street", -8, -60, 0, -44), ("Bell Row", 8, -60, 16, -44), ("Gate Road", -8, -68, 16, -60),
                  ("Graves", -24, -68, -8, -61), ("Orchard", 16, -68, 30, -61), ("", -1, -80, 9, -68), ("Churchyard", -8, -94, 16, -80)],
         specials=[("tower", 5, -31, 3, "bell tower"), ("gatehouse", 4, -74)],
         props=[("well", 12, -23), ("lamp", -6.5, -4), ("tree", -4, -41), ("tree", -2, -61.5), ("lamp", 15.5, -52), ("tree", -5, -84), ("statue", 12, -87), ("bell_gate", -10, 0)],
         hides=[("barrels", -12.3, 2, 5), ("haystack", -6, -24, 5), ("crates", 14.3, -40, 5), ("cart", -6, -50, 5), ("haystack", 14, -62, 5), ("barrels", 14.3, -56, 5), ("barrels", -12.3, -18.5, 5), ("crates", -6.5, -36.5, 5), ("barrels", -6.3, -66.6, 5), ("barrels", 8.4, -66.8, 5), ("crates", 13.5, -66.8, 5), ("barrels", -4, -61.4, 5), ("crates", -2.5, -66.8, 5)],
         villagers=[vill([(-6, -16), (9, -16)], BROWN, wait=2, speed=1.3, vision=5), vill([(-4, -38), (12, -38), (12, -24)], RED, wait=2, speed=1.3, vision=5, offset=4),
                    vill([(12, -47), (12, -58)], BLUE, wait=2, speed=1.3, vision=5, offset=7), vill([(-6, -64), (13, -64)], GREEN, wait=2, speed=1.3, vision=5, offset=2)],
         gates=[(-4, -46, 8, 15.2, -42), (4, -69, 10, -7.2, -57), (-8.3, -31.5, 7, -7.2, -24.5, 90)], keys=[(-21, -31.5), (27, -27.5), (-21, -64.5), (27, -64.5)], bat=(15.2, -93.4),
         start=(-12.5, 7), goal=(4, -91),
         route=[(-12.5, 7), (-11, -15), (-5, -22), (-5, -31), (-21, -31.5), (-5, -32), (0, -24), (13, -27), (27, -27.5), (13, -29), (12, -42), (12, -62), (27, -64.5), (12, -64), (-21, -64.5), (4, -65), (4, -90.5)],
         alt=[[(0, -42), (-4, -44), (-4, -62)]],
         sun=dict(sun_start_azimuth=-40, sun_start_elevation=26, azimuth_min=-60, azimuth_max=60, elevation_min=19, elevation_max=44),
         par=10, min_turns=8, hint="Four keys, three gates, four watchmen.", guide=["key", "crypt"], sun_note="player: az -60..60, height 19..44",
         notes=["The finale: everything together. Four keys, three sun gates, four watchmen.",
                "Two ways north from Bell Square: Gate Street behind its sun gate, or Bell Row past a watchman.",
                "The gatehouse opens only when sunlight reaches the crystal on Gate Road. Then the churchyard, and the crypt."]),
    # ── Beginner levels (played first, before "The Gargoyle's Watch"): one new idea each, no locks or
    # keys yet. Short streets, tall rows, narrow sun ranges. Order: walk and slide one shadow → read the
    # shade → turn the sun → two turns → a watchman. (num 11-15: internal; the game numbers levels by catalog order.)
    # The light in the way is 8 m or more in one go under the first sun: he lasts 6.6 m (1.2 s at 5.5 m/s). First garden = its gap.
    dict(num=11, node="Intro01", title="First Steps", act="Beginner", style=T, story=ACT1, widen=0, tall_rows=True,
         sun_lesson=(0, -17),   # in the bright patch, ahead of where the light stops him
         streets=[("Crypt Lane", -3, -36, 3, 12)],
         gardens=[(3, -30, 11, -16), (3, 4, 11, 12), (-11, 4, -3, 12)],   # no houses behind his start: the camera can come close
         specials=[("hall", 11, -40, 14, -16, "houses behind the garden")],
         props=[("lamp", 2.5, -31), ("well", 7.2, -20.5), ("statue", 8.6, -25.5), ("crooked_tree", -2.1, -2.6)],
         start=(0, 4), goal=(0, -33), bat=(-2.4, -28),
         route=[(0, 4), (0, -32.5)],
         sun=dict(sun_start_azimuth=33, sun_start_elevation=31, azimuth_min=28, azimuth_max=80, elevation_min=28, elevation_max=32), par=3, min_turns=1,
         hint="Slide your thumb: the shadows follow it.", guide=["move", "sun", "goal"],
         sun_note="player: az 28..80, height 28..32",
         notes=["Lesson: walk, then slide a shadow over one bright patch. A house is missing on the right: the sun shines in over the garden wall and blocks the lane.",
                "Thumb to the left: the shadow of the houses behind the garden slides left with it (60 px open a way, 160 px cover the patch). The light only ever moves away from Dracula."]),
    dict(num=12, node="Intro02", title="Sunlit Street", act="Beginner", style=T, widen=0, tall_rows=True,
         sun_lesson=(-1.6, -28.6),   # in the last patch
         streets=[("Sunlit Street", -4, -23, 5, 12), ("Crypt Lane", -4, -45, 1, -23)],
         gardens=[(-16, -40, -4, -29), (-14, -25, -4, -19), (-11, -11, -4, -5)],
         specials=[("hall", -18.6, -49, -15.6, -25, "houses behind the gardens"), ("hall", -16.3, -37, -13.3, -13), ("hall", -13.8, -21, -10.8, 3)],
         props=[("well", -8, -8.5), ("statue", -9.4, -22), ("lamp", 4.5, -9), ("lamp", 0.5, -36), ("washing_line", 0.5, -1.5), ("washing_cape", 0.5, -15)],
         start=(1.5, 8), goal=(-1.5, -42), bat=(4, -6.4),
         route=[(1.5, 8), (-1, 0), (-1, -8), (-2.8, -17), (-2.2, -34), (-1.5, -41.5)],
         sun=dict(sun_start_azimuth=-45, sun_start_elevation=28, azimuth_min=-85, azimuth_max=-40, elevation_min=26, elevation_max=30), par=3, min_turns=1,
         hint="Go round the light, or slide a shadow over it.", guide=["shade", "sun", "goal"],
         sun_note="player: az -85..-40, height 26..30",
         notes=["Lesson: go round the bright patches, cover the last one. The sun shines in from the left over three gardens, and each patch is bigger: two leave a way along the left, the third blocks the lane.",
                "Thumb to the right: the shadow of the houses behind the gardens slides right with it (30 px open a way, 150 px cover the patch)."]),
    dict(num=13, node="Intro03", title="The Lost Key", act="Beginner", style=T, widen=0, tall_rows=True,
         streets=[("Long Street", -3, -46, 3, 6), ("Key Alley", 3, -22, 23, -16)],
         gardens=[(14, -28, 24, -22), (3, -34, 12, -30)],
         props=[("well", 8, -17.6), ("lamp", 2.5, -3), ("lamp", 22.5, -16.5), ("lamp", -2.5, -36), ("key_sign", -3, -15.5)],
         keys=[(21.5, -19)],
         start=(0, 2), goal=(0, -43), bat=(-2.4, -15),
         route=[(0, 2), (0, -17.5), (20, -17.5), (20, -20.5), (0, -20.5), (0, -42.5)],
         sun=dict(sun_start_azimuth=32, sun_start_elevation=28, azimuth_min=26, azimuth_max=80, elevation_min=26, elevation_max=30), par=4, min_turns=2,
         hint="Fetch the key from the alley. Letting the shadows into the alley lets the light onto the way to the crypt.", guide=["key", "crypt"],
         sun_note="player: az 26..80, height 26..30",
         notes=["Lesson: the first key. The way to the crypt is dark at the start, but the door is locked and light blocks the alley with the key.",
                "Thumb to the left closes the gap in the alley's row and opens the one beside the crypt lane; thumb back to the right for the way out."]),
    dict(num=14, node="Intro04", title="Around the Corner", act="Beginner", style=T, widen=0, tall_rows=True,
         streets=[("Low Street", 15, -24, 21, 10), ("Mill Row", -3, -24, 21, -18), ("Crypt Lane", -3, -45, 3, -18)],
         gardens=[(21, -18, 35, -10), (3, -36, 13, -32)], specials=[("hall", 34.2, -30, 37.2, -6, "houses behind the garden")],
         props=[("fountain", 8.6, -22.4), ("lamp", 15.5, -2), ("lamp", 3.4, -18.5), ("bread_sign", 12.6, -23.8)],
         start=(18, 6), goal=(0, -42), bat=(19.8, -22.8),
         route=[(18, 6), (18, -21), (0, -21), (0, -41.5)],
         sun=dict(sun_start_azimuth=45, sun_start_elevation=28, azimuth_min=26, azimuth_max=80, elevation_min=26, elevation_max=30), par=4, min_turns=2,
         hint="Cover the light at each corner. What helped at the first one hurts at the next.", guide=["goal"],
         sun_note="player: az 26..80, height 26..30",
         notes=["Lesson: two corners, a sun turn at each. The light before the first corner needs a low side sun (thumb to the left: the houses behind the garden cover it),",
                "the narrow gap behind the second one the opposite (thumb back to the right until it closes). The closed lanes are dark at every angle, so turning never burns him there."]),
    dict(num=15, node="Intro05", title="The Watchman", act="Beginner", style=T, widen=0, tall_rows=True,
         streets=[("Watch Street", -3, -20, 3, 10), ("Little Square", -3, -34, 9, -20), ("Crypt Path", 3, -56, 9, -34)],
         gardens=[(3, -13, 15, 0)], specials=[("hall", 14.6, -25, 17.6, -1, "houses behind the garden")],
         props=[("well", 6.6, -23.5), ("lamp", 2.5, -17), ("lamp", 8.5, -36), ("watch_hut", 1.3, -32.8)],
         hides=[("haystack", -1.6, -25.5, 0)],   # no time limit: his first hiding place
         villagers=[vill([(6, -39), (1.2, -26)], RED, wait=2.0, speed=1.5, vision=5.0, start_near=20)],
         start=(0, 8), goal=(6, -53), bat=(-1.8, -32.4),
         route=[(0, 8), (0, -18), (2.5, -27), (6, -36), (6, -52.5)],
         sun=dict(sun_start_azimuth=50, sun_start_elevation=30, azimuth_min=40, azimuth_max=85, elevation_min=26, elevation_max=30), par=3, min_turns=1,
         hint="Hide, wait until the watchman turns his back, then bite him.", guide=["goal", "guard", "bite"],
         sun_note="player: az 40..85, height 26..30",
         notes=["Lesson: a watchman. A patch he knows first. Then the watchman sets off when Dracula reaches the square, walks up to the hay, looks at it, turns round and walks back: hide in the hay, follow him, bite.",
                "One sun turn (thumb to the left)."]),

    # Beside the road: the last one in level_catalog.tres, open when level 15 is won. The validator cannot solve it, SunriseCheck plays it.
    dict(num=16, node="Sunrise", title="Sunrise Run", act="Beside the road", style=V, widen=0, fields=True,
         streets=[("Sunrise Road", -8, -190, 8, 10)], gardens=[(-12, -190, -8, -14), (8, -190, 12, -14)],
         props=row(-4, 1) + row(-13, -1) + row(-22, 1)
             + [("wagon", -4.5, -30, 25), ("tree", 4.6, -37), ("scarecrow", -1.2, -38.5)]
             + row(-44, -1) + row(-53, 1) + row(-62, -1) + row(-71, 1)
             + [("stall_pumpkins", 4, -79), ("tree", -5, -80), ("scarecrow", 1.6, -87)]
             + row(-93, -1) + row(-102, 1) + row(-111, -1) + row(-120, 1)
             + [("crooked_tree", 4.4, -128), ("graves", -4.6, -130), ("tree", 3.6, -137)]
             + row(-142, -1) + row(-151, 1) + row(-160, -1) + row(-169, 1)
             + [("tree", s * 10.4, z) for s, z in ((-1, -20), (1, -29), (-1, -48), (1, -66), (-1, -84), (1, -98), (-1, -116), (1, -133), (-1, -147), (1, -164), (-1, -174), (1, -181))],
         bat=(-6.9, -52.0), start=(5, 5), goal=(0, -186),
         route=[(5, 5), (6, -4), (-6, -13), (6, -22), (-6, -44), (6, -53), (-6, -62), (6, -71), (-6, -93), (6, -102), (-6, -111), (6, -120),
                (-6, -142), (6, -151), (-6, -160), (6, -169), (0, -178), (0, -185.5)],
         hills=dict(z=-214, boxes=[(-90, -1.2, 80), (-1.2, 1.2, 64), (1.2, 90, 80)]),   # x from, x to, height; the dip lets a strip of sun run ahead of the rest
         sun=dict(sun_start_azimuth=0, sun_start_elevation=19.4, azimuth_min=0, azimuth_max=0, elevation_min=19.4, elevation_max=72),
         extra=dict(auto_sun="true", sunrise_hills="Vector2(80, -214)", camera_distance="7.5", camera_height="12.5", camera_pitch="52.0"),
         par=0, hint="The sun is rising!\nRun from the light.", sun_note="rises by itself: the light comes up the road behind him",
         notes=["The hills keep the road in shade; the sun climbs behind them, so the light comes up the road behind him. It is always near, never faster than he can run.",
                "He may run through the sun here. A dip in the hills lets one strip of sun run ahead along the middle of the road: cross it quickly.",
                "Each fence is open on the other side. The bat stands in a dead end, a drop of blood in another one."]),
]
def _widen(s, w):
    """Widen a street rect on its narrow axis around its centre line (squares >= 12 m stay)."""
    name, x0, z0, x1, z1 = s
    if min(x1 - x0, z1 - z0) >= 12: return s
    if x1 - x0 <= z1 - z0: return (name, x0 - w // 2, z0, x1 + w // 2, z1)
    return (name, x0, z0 - w // 2, x1, z1 + w // 2)

# Three drops of blood in each level (x, z), on or right beside the way, never needed to win. tools/start_search.gd --find-drops proposes spots, the validator proves them.
DROPS = {
    1: [(3.2, -5.8), (-8.8, -34.6), (-1.2, -57.4)],
    2: [(3, -16), (10, -25), (-1, -13.6)],
    3: [(9.8, 1), (15, -28.6), (25.8, -57)],
    4: [(-11.6, -21.8), (9.2, -33.8), (-9.2, -48.2)],
    5: [(0.4, -16.2), (24, -29.4), (-4, -43.8)],
    6: [(2.8, -17.8), (-3.6, -17), (8.4, -50.6)],
    7: [(1.8, -15), (1.4, -39.4), (-4.6, -62.2)],
    8: [(-8.8, -5.8), (5.6, -35.4), (5.6, -63.4)],
    9: [(-8.2, -20.2), (12.6, -37), (-12.2, -50.6)],
    10: [(-8.8, -19.8), (15.6, -31.4), (1.2, -65)],
    11: [(1, -3.4), (1.4, -11.8), (1, -25.4)],
    12: [(-2.4, -1.8), (-3.2, -14.6), (-3, -34.2)],
    13: [(1.4, -13), (4.6, -21.2), (1.4, -26.6)],
    14: [(19.4, -5.4), (9.4, -20.2), (1.4, -29)],
    15: [(1.4, -1.8), (1, -25.4), (4.6, -41)],
    16: [(-3.4, -34.6), (-6.4, -85), (6.6, -110)],
}
for _L in LEVELS:   # levels 1-3 have no side street for the bat: put it off the main route
    _L["drops"] = DROPS.get(_L["num"], [])
    _L.setdefault("bat", {1: (2.5, -31), 2: (8, -34.5), 3: (-1, -30)}.get(_L["num"]))
    # wider streets: house shadows then cover strips, not the whole street, so the sun angle matters
    _w = _L.get("widen", 4 if _L["style"] == T else 2)
    _L["streets"] = [_widen(s, _w) for s in _L["streets"]]
    # frame = streets (and gardens) + 5 m of houses on every side but the open bottom (where Dracula enters)
    _r = [s[1:5] for s in _L["streets"]] + _L.get("gardens", [])
    _L["frame"] = (min(r[0] for r in _r) - 5, min(r[1] for r in _r) - 5,
                   max(r[2] for r in _r) + 5, max(s[4] for s in _L["streets"]))

# ── layout geometry (shared by the map and the build) ───────────────────────────────────
# piece: cells along the street, cells deep, metres along, metres deep, prop axis that runs along the street
PIECES = {"cottage_l": (6, 5, 6.1, 4.5, "x"), "cottage_s": (4, 4, 4.1, 3.7, "x"),
          "facade_short": (8, 3, 8.0, 3.0, "z"), "fence": (2, 1, 2.4, 0.2, "x"), "garden_wall": (2, 1, 2.4, 0.45, "x"),
          "low_wall": (2, 1, 2.4, 0.45, "x")}   # knee-high, a step inside the garden: its own shadow must not make a dark strip along the street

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
    garden = {c for c in built if any(in_rect(c[0] + .5, c[1] + .5, g) for g in L.get("gardens", []))}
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
                    if L.get("tall_rows"):   # first lessons: unbroken tall rows, the shade is easy to read
                        rnd.random()
                        order = ["facade_short", "cottage_s", "garden_wall"]
                    if any(in_rect(c[0] + .5, c[1] + .5, r) for r in L.get("cottages", [])):   # only low houses here: their shadows stay short
                        order = ["cottage_s", "garden_wall"]
                else:
                    order = ["cottage_l", "cottage_s"] if rnd.random() < 0.5 else ["cottage_s", "cottage_l"]
                    order = (["fence"] if rnd.random() < 0.18 else []) + order + ["fence"]
                if c in garden:
                    order = ["fence" if L.get("fields") else "low_wall"]   # a garden beside the street: no house, the sun comes in
                for k in order:
                    a, d = PIECES[k][:2]
                    fp = [(c[0] + t[0] * i - n[0] * j, c[1] + t[1] * i - n[1] * j) for i in range(a) for j in range(d)]
                    if all(p in built and p not in used and (c in garden or p not in garden) for p in fp):
                        used.update(fp)
                        out.append(_place(k, fp, n))
                        nxt = a0 + a
                        break
    return out

def _place(k, fp, n):
    a, d, sa, sd, axis = PIECES[k]
    xs, zs = [p[0] for p in fp], [p[1] for p in fp]
    off = d / 2 - sd / 2 - (1.0 if k == "low_wall" else 0.1)   # front face this far behind the street edge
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
    for g in L.get("gardens", []):
        a, b = P(g[0], g[1])
        o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="#8c9a66"/>' % (a, b, (g[2] - g[0]) * S, (g[3] - g[1]) * S))
    for s in L["streets"]:
        a, b = P(s[1], s[2])
        o.append('<rect x="%g" y="%g" width="%g" height="%g" fill="%s"/>' % (a, b, (s[3] - s[1]) * S, (s[4] - s[2]) * S, st["street"]))
    for k, cx, cz, yaw, sx, sz in frontage(L):
        a, b = P(cx - sx / 2, cz - sz / 2)
        w, d = sx * S, sz * S
        if k in ("fence", "garden_wall", "low_wall"):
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
    for k, x, z, *_ in L.get("props", []):
        cx, cz = P(x, z)
        if k == "tree": o.append('<circle cx="%g" cy="%g" r="%g" fill="#5f7a3e" stroke="%s" stroke-width="1.3"/><circle cx="%g" cy="%g" r="%g" fill="#73904c"/>' % (cx, cz, 1.7 * S, INK, cx - 3, cz - 3, .8 * S))
        elif k == "pillar": o.append('<circle cx="%g" cy="%g" r="%g" fill="#8d8a93" stroke="%s" stroke-width="1.5"/>' % (cx, cz, .65 * S, INK))
        elif k == "well": o.append('<circle cx="%g" cy="%g" r="%g" fill="#9a958c" stroke="%s" stroke-width="1.5"/><circle cx="%g" cy="%g" r="%g" fill="#5d86a3"/>' % (cx, cz, .9 * S, INK, cx, cz, .5 * S))
        elif k == "statue": o.append('<rect x="%g" y="%g" width="24" height="24" fill="#a19c92" stroke="%s" stroke-width="1.5"/><circle cx="%g" cy="%g" r="5" fill="%s"/>' % (cx - 12, cz - 12, INK, cx, cz, INK))
        elif k == "wagon": o.append('<rect x="%g" y="%g" width="21" height="44" rx="6" fill="#d8cfb6" stroke="%s" stroke-width="1.5"/>' % (cx - 10.5, cz - 22, INK))
        elif k == "fence": o.append('<rect x="%g" y="%g" width="24" height="4" fill="#8a6a55" stroke="%s"/>' % (cx - 12, cz - 2, INK))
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
    for p in L.get("keys", []):
        cx, cz = P(*p)
        o.append('<circle cx="%g" cy="%g" r="9" fill="#dcae61" stroke="%s" stroke-width="3"/>' % (cx, cz, INK))
    for x, z, w, kx, kz, *yaw in L.get("gates", []):
        dx, dz = (0, w / 2) if yaw else (w / 2, 0)
        (ax, az), (bx, bz), (cx, cz) = P(x - dx, z - dz), P(x + dx, z + dz), P(kx, kz)
        o.append('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="#b03a2e" stroke-width="6"/><path d="M%g %g l8 11 l-8 11 l-8 -11 z" fill="#5fc9e8" stroke="%s" stroke-width="2"/>' % (ax, az, bx, bz, cx, cz - 11, INK))
    if L.get("bat"):
        bx, bz = P(*L["bat"])
        o.append('<path d="M%g %g q-6 -9 -14 -4 q5 1 4 7 q4 -3 10 -3 q6 0 10 3 q-1 -6 4 -7 q-8 -5 -14 4 z" fill="#4b2a6b" stroke="%s"/>' % (bx, bz, INK))
    for p in L["drops"]:
        o.append('<path d="M%g %g q9 12 0 17 q-9 -5 0 -17 z" fill="#c01a2a" stroke="%s" stroke-width="1.5"/>' % (P(p[0], p[1] - .8) + (INK,)))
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
<span><b class="sw" style="background:#dcae61;border-radius:50%"></b>key (opens the crypt)</span>
<span><b class="sw" style="background:#c01a2a;border-radius:0 50% 50% 50%"></b>drop of blood</span>
<span><b class="sw" style="background:#b03a2e"></b>sun gate</span>
<span><b class="sw" style="background:#5fc9e8"></b>crystal (sunlight on it opens the gate)</span>
<span><b class="sw" style="background:#f2c14e;border-radius:50%"></b>lamp</span>
<span><b class="fence"></b>garden fence</span>
<span><b class="fence" style="border-top-color:#77727a"></b>stone wall</span>
</div>"""

def page():
    cards = []
    for L in sorted(LEVELS, key=lambda L: L["num"]):
        if L["num"] == 0: continue   # the test level
        notes = "".join("<li>%s</li>" % n for n in L["notes"])
        cards.append('<section>%s<ul>%s<li class="sun">Sun: %s</li></ul></section>' % (svg(L), notes, L["sun_note"]))
    return """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Count Shadow: level maps</title>
<style>
body{margin:0;padding:20px;background:#e9dcbc;color:#3b2a1a;font:15px/1.45 Georgia,serif}
h1{font:bold 24px "Segoe Print","Bradley Hand",cursive;margin:0 0 6px}
p.lead{margin:0 0 14px;max-width:900px}
.grid{display:flex;flex-wrap:wrap;gap:22px;align-items:flex-start}
section{background:#f3e7cc;border:2px solid #3b2a1a;border-radius:6px;box-shadow:3px 4px 0 #3b2a1a33;width:min(100%%,460px)}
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
