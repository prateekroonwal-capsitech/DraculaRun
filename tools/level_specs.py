"""Blockout specs for the Act I-II levels added in fix-plan D1 (see tools/make_level.py).
Props: (scene key, x, z[, rotation deg]). Street floor is x -W/2..W/2, start near z 0, goal far -z.
Sun: azimuth 0 = sun ahead (shadows fall back toward the start); -90 = sun on the left (shadows fall +x)."""

LEVELS = {}

# 4 Rooftop Gaps (Act I): the street zig-zags between houses built across it (each blocks half
# the street); a row of pillars between the 2nd and 3rd house leaves stepping-stone shadows with
# narrow lit gaps to hop. 47 m.
LEVELS["rooftop_gaps"] = dict(
    node="Level06", number=4, title="Rooftop Gaps", par=1,
    about="Rooftop Gaps: houses built across alternate halves of the street force a zig-zag; between them a row of pillars casts stepping-stone shadows with lit gaps Dracula hops (up to 1 m).",
    hint="A narrow strip of sun can be hopped.",
    width=16,
    sun=dict(sun_start_azimuth=-40, sun_start_elevation=34, azimuth_min=-75, azimuth_max=75, elevation_min=30, elevation_max=55),
    length=64, grid_length=56, start=(5, -2), goal=(-4.5, -47),
    props=[("facade", 9.6, -4), ("facade", -9.6, -4),
           ("facade_short", -4, -11, 90), ("facade_short", 4, -23, 90), ("facade_short", -4, -35, 90),
           ("pillar", -6, -17), ("pillar", -3.6, -17), ("pillar", -1.2, -17),
           ("pillar", 6, -29), ("pillar", 3.6, -29), ("pillar", 1.2, -29),
           ("facade", 9.6, -40), ("statue", 4.5, -41), ("tree", -9, -26), ("facade", -9.6, -45)],
    bat=(-6.5, -21),
)

# 5 Market Square (Act I finale): a 24 m plaza split by a long market hall into two routes that
# rejoin at the fountain: the west arcade (shade under its vault, sun high) or the east trees and
# statue (sun low). A dead-end corner behind the wagon hides the bat. 50 m.
LEVELS["market_square"] = dict(
    node="Level07", number=5, title="Market Square", par=2,
    about="Market Square: a 24 m plaza. A market hall down the middle splits it into the west arcade route and the east tree route; they rejoin at the fountain before the crypt. The bat sits in a corner behind the wagon.",
    hint="Two ways through the market. Choose your shadows.",
    width=24,
    sun=dict(sun_start_azimuth=-30, sun_start_elevation=35, azimuth_min=-80, azimuth_max=80, elevation_min=15, elevation_max=65),
    length=66, grid_length=59, start=(0, -2), goal=(-7, -50),
    props=[("facade", -13.6, -4), ("facade", 13.6, -4), ("facade_short", 0, -8, 90),
           ("chapel", 0, -24),
           ("arcade", -7, -18), ("arcade", -7, -28), ("pillar", -10, -34),
           ("tree", 6, -15), ("statue", 8, -22), ("tree", 5, -29), ("tree", 9.5, -33),
           ("well", 0, -40), ("wagon", 9, -44), ("facade", 13.6, -47), ("facade", -13.6, -38), ("ruin", -3, -46)],
    bat=(10.8, -48),
)

# 7 Lantern Lane (Act II): an S-shaped lane (cottages jut out from alternate sides). A slow
# villager walks the S and back; his own shadow is shade, and the nooks behind each bend hide
# a cart / crate stack. 53 m.
VCOL = dict(tunic_color="Color(0.5, 0.3, 0.14, 1)", cap_color="Color(0.3, 0.2, 0.1, 1)")
LEVELS["lantern_lane"] = dict(
    node="Level08", number=7, title="Lantern Lane", par=1, village=True,
    about="Lantern Lane: cottages jut into the lane from alternate sides, so it bends like an S. A slow villager walks the S and back; his shadow is walkable shade (ShadeGrid moving casters). Cart and crates in the nooks behind the bends.",
    tutorial=["Villagers cast shade too. Walk in his shadow, behind his back.", "If he turns around, duck into a nook: the cart or the crates."],
    width=14,
    sun=dict(sun_start_azimuth=-50, sun_start_elevation=24, azimuth_min=-70, azimuth_max=70, elevation_min=18, elevation_max=40, min_sun_adjustments=1),
    length=70, grid_length=62, start=(-4, -2), goal=(-4, -53),
    road=[(-5.5, 3.5), (-19.5, 3.5), (-33.5, 3.5), (-47.5, 3.5)],
    props=[("facade_short", -10.5, -4), ("cottage_l", 9.4, -6, 90), ("tree", -3.5, -7.5),
           ("cottage_l", -4, -15), ("cottage_l", 4, -28), ("cottage_l", -4, -41),
           ("cottage_s", 9, -16, 90), ("cottage_s", -9, -27, -90), ("cottage_s", 9, -40, 90), ("cottage_l", -9.4, -51, -90),
           ("lamp", 5.5, -9), ("lamp", -5.5, -34), ("well", 4.5, -47), ("tree", 1.5, -10), ("tree", -1, -35.5)],
    hides=[("cart", -4.6, -20.5, 8), ("crates_hide", 4.8, -33.5, 8)],
    villagers=[dict(name="VillagerLantern", path=[(3, -6), (3, -19), (-2.5, -23), (-2.5, -32), (2.5, -36), (2.5, -47)],
                    set=dict(patrol_mode=1, wait_time=2, walk_speed=1.0, start_time_offset=0, vision_range=5.0, lantern_spot_radius=1.2, **VCOL))],
    bat=(5.8, -51),
)

# 9 Two Watchmen (Act II): two lanes split by a row of cottages with 2 m alleys between them.
# One watchman paces each lane; Dracula switches lanes through the alleys to keep behind them.
# 62 m.
LEVELS["two_watchmen"] = dict(
    node="Level09", number=9, title="Two Watchmen", par=3, village=True,
    about="Two Watchmen: a row of cottages splits the street into two lanes, with 2 m alleys between them. One watchman paces each lane at a different rhythm; switch lanes through the alleys, hide in the haystack or the barrels. Stepping-stone shadows from pillars before the crypt.",
    hint="Two watchmen, two rhythms. Switch lanes behind their backs.",
    width=18,
    sun=dict(sun_start_azimuth=35, sun_start_elevation=28, azimuth_min=-75, azimuth_max=75, elevation_min=18, elevation_max=45, min_sun_adjustments=1),
    length=78, grid_length=70, start=(5.5, -2), goal=(-1, -62),
    road=[(-5.5, 3.5), (-19.5, 3.5), (-33.5, 3.5), (-47.5, 3.5), (-58, 2)],
    props=[("facade_short", -10.5, -6), ("facade_short", 10.5, -6),
           ("cottage_s", 0, -15), ("cottage_s", 0, -21.7), ("cottage_s", 0, -28.4), ("cottage_s", 0, -35.1), ("cottage_s", 0, -41.8),
           ("facade_short", -10.5, -22), ("facade_short", 10.5, -30), ("facade_short", -10.5, -40), ("facade_short", 10.5, -48),
           ("pillar", -6, -52), ("pillar", -3, -52), ("pillar", 0, -52), ("pillar", 3, -52), ("lamp", 6, -10), ("lamp", -6, -46)],
    hides=[("haystack", -7.3, -30, 6), ("barrels", 7.8, -38, 6), ("crates_hide", 7.6, -20, 6)],
    villagers=[dict(name="VillagerRed", path=[(-5, -14), (-5, -32)],
                    set=dict(patrol_mode=1, wait_time=2.5, walk_speed=1.3, start_time_offset=0, vision_range=4.5, lantern_spot_radius=1.0,
                             tunic_color="Color(0.55, 0.16, 0.14, 1)")),
               dict(name="VillagerBlue", path=[(4.6, -46), (4.6, -26)],
                    set=dict(patrol_mode=1, wait_time=3, walk_speed=1.1, start_time_offset=3, vision_range=4.5, lantern_spot_radius=1.0,
                             tunic_color="Color(0.18, 0.28, 0.55, 1)"))],
    bat=(-7, -49),
)

# 10 The Bell Gate (Act II finale): the Order's bell tower stands in the street and runs the sun
# on a loop (auto sun, one Hold the Sun); its tall shadow sweeps round as the sun moves. Houses
# across alternate halves zig-zag the street; a villager guards the gatehouse before the crypt.
# 70 m.
LEVELS["bell_gate"] = dict(
    node="Level10", number=10, title="The Bell Gate", par=0, village=True,
    about="The Bell Gate: the Order's bell tower stands mid-street and runs the sun on a loop (auto sun, one Hold the Sun); its long shadow sweeps as the sun moves. Houses across alternate halves zig-zag the route; a villager paces in front of the gatehouse; three hide spots at the turns.",
    hint="The bells move the sun. Hold it once, when it matters.",
    width=16,
    sun=dict(sun_start_azimuth=-45, sun_start_elevation=25, azimuth_min=-70, azimuth_max=70, elevation_min=18, elevation_max=40, min_sun_adjustments=2),
    extra=dict(auto_sun="true", auto_sun_keys="PackedVector2Array(-45, 25, 10, 22, 55, 20, -10, 20)", auto_sun_first_hold_bonus="16.0"),
    length=86, grid_length=78, start=(-5, -2), goal=(0, -70),
    road=[(-5.5, 3.5), (-19.5, 3.5), (-33.5, 3.5), (-47.5, 3.5), (-61.5, 3.5)],
    props=[("cottage_s", -10, -3, -90), ("cottage_l", 10.4, -6, 90),
           ("cottage_l", 4.5, -13), ("watch_tower", 0, -28), ("cottage_l", -4.5, -40),
           ("cottage_s", -10, -18, -90), ("cottage_s", 10, -24, 90), ("cottage_l", 10.4, -36, 90), ("cottage_s", -10, -48, -90),
           ("well", 4, -46), ("gatehouse", 0, -62), ("lamp", -5, -55), ("lamp", 5, -55)],
    hides=[("barrels", -6.8, 1.5, 12), ("haystack", -5, -14, 12), ("crates_hide", 5, -33, 12), ("cart", -5, -50, 12)],
    villagers=[dict(name="VillagerGate", path=[(-4.5, -56), (4.5, -56)],
                    set=dict(patrol_mode=1, wait_time=3, walk_speed=1.1, start_time_offset=0, vision_range=4.5, lantern_spot_radius=1.0))],
    bat=(6, -41),
)
