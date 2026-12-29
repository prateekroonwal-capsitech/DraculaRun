"""Writes Shadow Run level scenes from the street layouts in tools/level_maps.py (the same data the
top-down maps are drawn from). Usage: python tools/make_level.py 4 5 ...  (level numbers; no args = all)
Then: godot --headless --path . --import, and validate (tools/reach_preview.gd / LevelValidatorRunner).
The generator overwrites the .tscn: change the layout in level_maps.py, not the scene.

Phone budget: houses are prop instances only along street edges (they are the shade casters); block
interiors are a handful of solid boxes on the obstacle layer (no shade rays) plus ONE MultiMesh for
all back-yard ground (one draw call)."""
import sys, os, math, importlib.util
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("level_maps", os.path.join(ROOT, "tools", "level_maps.py"))
M = importlib.util.module_from_spec(spec); spec.loader.exec_module(M)

SR = "res://game/scenes/gameplay/shadow_run/"
MAT = "res://game/assets/materials/"
SCENES = {
    "facade": SR + "props/casters/building_facade.tscn", "facade_short": SR + "props/casters/building_facade_short.tscn",
    "facade_short_b": SR + "props/casters/building_facade_short_b.tscn", "facade_short_c": SR + "props/casters/building_facade_short_c.tscn",
    "chapel": SR + "props/casters/chapel_block.tscn", "statue": SR + "props/casters/statue.tscn",
    "tree": SR + "props/casters/tree.tscn", "pillar": SR + "props/casters/pillar.tscn",
    "wagon": SR + "props/casters/covered_wagon.tscn", "arch": SR + "props/casters/stone_arch.tscn",
    "arcade": SR + "props/casters/arcade_vault.tscn", "tower": SR + "props/casters/watch_tower.tscn",
    "gatehouse": SR + "props/casters/gatehouse.tscn",
    "cottage_s": SR + "props/village/cottage_small.tscn", "cottage_l": SR + "props/village/cottage_large.tscn",
    "well": SR + "props/village/stone_well.tscn", "lamp": SR + "props/village/lamp_post.tscn",
    "fence": SR + "props/village/fence_section.tscn", "fence_body": SR + "props/village/fence_body.tscn", "garden_wall": SR + "props/village/garden_wall.tscn",
    "low_wall": SR + "props/village/garden_wall.tscn",
    "haystack": SR + "props/village/hide/haystack_hide.tscn", "barrels": SR + "props/village/hide/barrel_hide.tscn",
    "cart": SR + "props/village/hide/covered_cart_hide.tscn", "crates": SR + "props/village/hide/crate_stack_hide.tscn",
}
# one landmark a level, built by tools/make_landmarks.gd
SCENES.update({k: SR + "props/landmarks/%s.tscn" % k for k in ("crooked_tree", "washing_line", "washing_cape", "watch_hut", "fountain", "bread_sign", "key_sign", "gargoyle",
    "chapel_front", "garlic_load", "gap_barrel", "stall_cream", "stall_pumpkins", "windmill", "mill_sails", "scarecrow", "lantern_face", "lantern_sign", "graves", "bell_grave", "gnome_bridge", "gnome", "bell_gate")})

# phones: use the single-mesh copies written by tools/merge_props.gd where they exist
for _k, _p in list(SCENES.items()):
    _m = SR + "props/merged/" + _p.rsplit("/", 1)[1]
    if os.path.exists(os.path.join(ROOT, _m[len("res://"):])):
        SCENES[_k] = _m

def q(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

# Five evenings (assets/environments/evening_<name>.tres, assets/materials/backdrop_<name>.tres): levels, colour and strength of the
# sun. ShadowRun.tscn itself has the orange one.
EVENINGS = {
    "gold": (("Intro01", "Intro02", "Intro05", "Sunrise"), (1, .84, .52), 2.6), "orange": (("Intro04", "Intro03", "Level01"), (1, .78, .5), 2.5),
    "violet": (("Level02", "Level03", "Level06", "Level07"), (1, .7, .5), 2.5), "mist": (("Level04", "Level05", "Level08"), (1, .8, .62), 2.4),
    "red": (("Level09", "Level10"), (1, .61, .42), 2.9)}

FLOOR_TILE = 16.0   # m, largest floor tile: each tile gets only the lights near it
APRON = 20.0        # m of yard ground round the floor, past the level's edge

def xf(x, z, yaw=0.0, y=0.0):
    r = math.radians(yaw)
    c, s = round(math.cos(r), 6) + 0.0, round(math.sin(r), 6) + 0.0
    return "Transform3D(%g, 0, %g, 0, 1, 0, %g, 0, %g, %g, %g, %g)" % (c, s, -s, c, round(x, 3), y, round(z, 3))

def camera_rail(L, step=0.5, rmax=7.0):
    """The camera's path: the route from the start to the crypt with every corner rounded by a circular
    arc (radius up to rmax, never more than half a shared segment), sampled every `step` metres.
    No repeated points, so the camera never meets a zero-length piece."""
    pts = []
    for p in [tuple(L["start"][:2])] + [tuple(p[:2]) for p in L["route"]]:
        if not pts or math.dist(p, pts[-1]) > 0.3:
            pts.append(p)
    g = tuple(L["goal"][:2])
    if math.dist(pts[-1], g) < 1.0:
        pts[-1] = g
    else:
        pts.append(g)
    keep = [pts[0]]                         # drop points on a straight line
    for i in range(1, len(pts) - 1):
        a, b, c = keep[-1], pts[i], pts[i + 1]
        if abs((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])) > 1e-6:
            keep.append(b)
    keep.append(pts[-1])
    pts, n = keep, len(keep)
    out = [pts[0]]
    for i in range(1, n - 1):
        ax, az = pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]
        bx, bz = pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]
        la, lb = math.hypot(ax, az), math.hypot(bx, bz)
        ax, az, bx, bz = ax / la, az / la, bx / lb, bz / lb
        theta = math.acos(max(-1.0, min(1.0, ax * bx + az * bz)))
        t = min(la * (0.5 if i > 1 else 0.9), lb * (0.5 if i < n - 2 else 0.9), rmax * math.tan(theta / 2))
        r = t / math.tan(theta / 2)
        cross = ax * bz - az * bx
        A = (pts[i][0] - ax * t, pts[i][1] - az * t)
        nx, nz = (-az, ax) if cross > 0 else (az, -ax)
        C = (A[0] + nx * r, A[1] + nz * r)
        a0 = math.atan2(A[1] - C[1], A[0] - C[0])
        sweep = theta if cross > 0 else -theta
        k = max(2, int(abs(sweep) * r / 0.1))
        out += [(C[0] + r * math.cos(a0 + sweep * j / k), C[1] + r * math.sin(a0 + sweep * j / k)) for j in range(k + 1)]
    out.append(pts[-1])
    fine = [out[0]]
    for p in out[1:]:
        if math.dist(p, fine[-1]) > 1e-4:
            fine.append(p)
    cum = [0.0]
    for i in range(1, len(fine)):
        cum.append(cum[-1] + math.dist(fine[i - 1], fine[i]))
    m = max(2, int(round(cum[-1] / step)) + 1)
    dense, j = [], 0
    for k in range(m):
        d = cum[-1] * k / (m - 1)
        while j < len(fine) - 2 and cum[j + 1] < d:
            j += 1
        f = (d - cum[j]) / max(cum[j + 1] - cum[j], 1e-9)
        dense.append((fine[j][0] + (fine[j + 1][0] - fine[j][0]) * f, fine[j][1] + (fine[j + 1][1] - fine[j][1]) * f))
    return dense

def cats(L):
    """A cat at the first corner where he comes from below and goes on to the side: it runs that way, ahead of him, to a free
    spot beside the middle of the street, and stays there. x, z, and the way it runs."""
    r = [tuple(L["start"][:2])] + [tuple(p[:2]) for p in L["route"]]
    busy = [p[1:3] for p in L.get("props", []) + L.get("hides", [])] + [k[:2] for k in L.get("keys", [])] + ([L["bat"]] if L.get("bat") else [])
    street = lambda x, z: any(x0 <= x <= x1 and z0 <= z <= z1 for _, x0, z0, x1, z1, *_ in L["streets"])
    for a, b, c in zip(r, r[1:], r[2:]):
        if b[1] - a[1] < -5 and abs(c[0] - b[0]) > 8 and abs(c[1] - b[1]) < 3 and all(math.dist(b, p) > 1.8 for p in busy):
            way = math.copysign(1, c[0] - b[0])
            for far in range(min(int(abs(c[0] - b[0])), 12), 4, -1):
                for side in (-1.4, 1.4):          # behind him in the picture first
                    line = [(b[0] + way * far * k / 12, b[1] + side * k / 12) for k in range(13)]
                    if all(street(x + i, z + j) for x, z in line for i in (-.5, .5) for j in (-.5, .5)) \
                            and all(math.dist(q, p) > 1.3 for q in line for p in busy):
                        return [(b[0], b[1], way * far, side)]
    return []

def crows(L):
    """Two or three crows on the way to the crypt (one each 16 m, never at the start or the door), beside the middle of the
    street and clear of props, gates and guards' ends."""
    rail = camera_rail(L); out = []; n = len(rail)
    busy = [p[1:3] for p in L.get("props", []) + L.get("hides", []) + [("cat", *c) for c in cats(L)] + [("cat", x + dx, z + dz) for x, z, dx, dz in cats(L)]] + [g[:2] for g in L.get("gates", [])] + [g[3:5] for g in L.get("gates", [])] + [k[:2] for k in L.get("keys", [])]
    want = max(1, min(3, n // 32))                      # rail points are half a metre apart
    for i in range(want):
        for j in sorted(range(14, n - 12), key=lambda j: abs(j - n * (i + 1) / (want + 1))):
            (ax, az), (bx, bz) = rail[j - 1], rail[j + 1]; d = math.dist((ax, az), (bx, bz)); side = 0.7 if i % 2 else -0.7
            p = (rail[j][0] - (bz - az) / d * side, rail[j][1] + (bx - ax) / d * side)
            free = any(x0 + .8 < p[0] < x1 - .8 and z0 + .8 < p[1] < z1 - .8 for _, x0, z0, x1, z1, *_ in L["streets"])   # not against a wall
            if free and all(math.dist(p, b) > 1.8 for b in busy) and all(math.dist(p, q) > 8 for q in out):
                out.append(p); break
    return out

def build(L):
    village = L["style"] == M.V
    x0, z0, x1, z1 = L["frame"]
    W, D = x1 - x0, z1 - z0
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    houses, blocks = M.frontage(L), M.blocks(L)
    items = []                                  # (scene key, node name, transform, extra property lines)
    for i, (k, hx, hz, yaw, _, _) in enumerate(houses):
        items.append((k, "%s_%d" % (k, i), xf(hx, hz, yaw, -0.5 if k == "low_wall" else 0.0), []))   # the 1 m wall, sunk halfway
    for i, s in enumerate(L.get("specials", [])):
        k = s[0]
        if k == "hall":                         # a market hall from 3 m x 8 m facade blocks
            cols, rows = max(1, round((s[3] - s[1]) / 3)), max(1, round((s[4] - s[2]) / 8))
            for a in range(cols):
                for b in range(rows):
                    items.append(("facade_short", "hall%s_%d_%d" % (i or "", a, b), xf(s[1] + (a + .5) * (s[3] - s[1]) / cols, s[2] + (b + .5) * (s[4] - s[2]) / rows), []))
        elif k == "arcade":                     # vault rotated to run along z, pillars on the street side
            items.append(("arcade", "arcade_%d" % i, xf(s[3] - 0.5 - 2.2, (s[2] + s[4]) / 2, 90), []))
        elif k in ("tower", "gatehouse", "chapel", "arch"):
            items.append((k, "%s_%d" % (k, i), xf(s[1], s[2]), []))
    for i, p in enumerate(L.get("props", [])):
        items.append((p[0], "%s_p%d" % (p[0], i), xf(p[1], p[2], p[3] if len(p) > 3 else 0), []))
    for i, h in enumerate(L.get("hides", [])):
        items.append((h[0], "%s_hide_%d" % (h[0], i), xf(h[1], h[2]), ["max_hide_time = %g" % (h[3] if len(h) > 3 else 12)]))
    # Fences: one MultiMesh draws them all (61 in L10 were 61 draw calls); each keeps its own
    # collision body. 12 floats per instance: basis rows with the origin, read from its transform.
    fence_buf = []
    for k, name, t, extra in items:
        if k == "fence":
            n = [float(v) for v in t[len("Transform3D("):-1].split(",")]
            fence_buf += [n[0], n[3], n[6], n[9], n[1], n[4], n[7], n[10], n[2], n[5], n[8], n[11]]
    items = [("fence_body" if it[0] == "fence" else it[0],) + tuple(it[1:]) for it in items]
    # Town houses take turns between three versions (same walls, shade and collision; other doors, windows).
    turn = 0
    for i, it in enumerate(items):
        if it[0] == "facade_short":
            items[i] = (("facade_short", "facade_short_b", "facade_short_c")[(turn * 2 + turn // 3) % 3],) + tuple(it[1:])
            turn += 1
    used = sorted({it[0] for it in items})

    ext = [("Script", SR + "level/ShadowLevel.gd", "1_level"), ("Script", SR + "level/ShadeGrid.gd", "2_grid"),
           ("PackedScene", SR + "ShadowRun.tscn", "3_game"), ("PackedScene", SR + "props/goal/CryptDoor.tscn", "4_goal"),
           ("Material", MAT + ("ground_ochre.tres" if village else "village/cobblestone.tres"), "5_street"),
           ("Material", MAT + "ground_edge.tres", "6_yard"),
           ("PackedScene", SR + "props/collectibles/LostBat.tscn", "7_bat")]
    ext.append(("PackedScene", SR + "props/life/Crow.tscn", "7_crow"))
    if L["drops"]:
        ext.append(("PackedScene", SR + "props/collectibles/BloodDrop.tscn", "7_drop"))
    if cats(L):
        ext.append(("PackedScene", SR + "props/life/Cat.tscn", "7_cat"))
    if L.get("villagers"):
        ext.append(("PackedScene", SR + "villager/Villager.tscn", "8_villager"))
    if L.get("keys"):
        ext.append(("PackedScene", SR + "props/collectibles/CryptKey.tscn", "8_key"))
    if L.get("gates"):
        ext.append(("PackedScene", SR + "props/merged/SunGate.tscn", "8_gate"))
    if village: ext.append(("AudioStream", "res://game/assets/audio/music/village_tune.ogg", "9_music"))
    evening, (_, sun, energy) = next((n, e) for n, e in EVENINGS.items() if L["node"] in e[0])
    if evening != "orange":
        ext += [("Environment", "res://game/assets/environments/evening_%s.tres" % evening, "9_env"),
                ("Material", MAT + "backdrop_%s.tres" % ("castle" if L.get("castle") else evening), "9_hills")]
    if L.get("story"):
        ext.append(("Texture2D", "res://game/assets/sprites/single/ui/story/" + L["story"]["art"], "act_art"))
    ext += [("PackedScene", SCENES[k], "p_" + k) for k in used]
    if fence_buf:
        ext.append(("ArrayMesh", SR + "props/merged/fence_section_mesh.res", "fence_mesh"))

    o = ["[gd_scene format=3]", ""]
    o += ['[ext_resource type="%s" path="%s" id="%s"]' % e for e in ext]
    # Floor in tiles of at most FLOOR_TILE m: the Mobile renderer gives each mesh the nearest
    # 8 lights of its whole box, so one level-sized floor lit every pixel with all of them.
    nx, nz = math.ceil(W / FLOOR_TILE), math.ceil(D / FLOOR_TILE)
    tw, td = W / nx, D / nz
    o += ["", '[sub_resource type="BoxMesh" id="Mesh_floor"]', "size = Vector3(%g, 0.2, %g)" % (tw, td), "",
          # Apron: four strips round the floor (it lay under all of it, drawn and then hidden)
          '[sub_resource type="BoxMesh" id="Mesh_apron_ns"]', "size = Vector3(%g, 0.2, %g)" % (W + 2 * APRON, APRON), "",
          '[sub_resource type="BoxMesh" id="Mesh_apron_we"]', "size = Vector3(%g, 0.2, %g)" % (APRON, D), "",
          '[sub_resource type="BoxShape3D" id="Shape_ground"]', "size = Vector3(%g, 0.2, %g)" % (W + 2 * APRON, D + 2 * APRON), "",
          '[sub_resource type="BoxMesh" id="Mesh_unit"]', "size = Vector3(1, 1, 1)", ""]
    buf = []
    for b in blocks:                            # back-yard slabs: 12 floats per instance (basis rows with origin)
        w, d = b[2] - b[0], b[3] - b[1]
        buf += [w, 0, 0, (b[0] + b[2]) / 2, 0, 0.05, 0, 0.025, 0, 0, d, (b[1] + b[3]) / 2]
    o += ['[sub_resource type="MultiMesh" id="MM_yards"]', "transform_format = 1", "instance_count = %d" % len(blocks),
          'mesh = SubResource("Mesh_unit")', "buffer = PackedFloat32Array(%s)" % ", ".join("%g" % v for v in buf), ""]
    if fence_buf:
        o += ['[sub_resource type="MultiMesh" id="MM_fences"]', "transform_format = 1", "instance_count = %d" % (len(fence_buf) // 12),
              'mesh = ExtResource("fence_mesh")', "buffer = PackedFloat32Array(%s)" % ", ".join("%g" % v for v in fence_buf), ""]
    for i, b in enumerate(blocks):
        o += ['[sub_resource type="BoxShape3D" id="Block_%d"]' % i, "size = Vector3(%g, 2, %g)" % (b[2] - b[0], b[3] - b[1]), ""]
    hills = L.get("hills")   # sunrise run: boxes as high as the painted hills, nobody sees them, they only throw shade
    for i, (hx0, hx1, high) in enumerate(hills["boxes"] if hills else []):
        for kind in ("BoxMesh", "BoxShape3D"):
            o += ['[sub_resource type="%s" id="Hill_%s_%d"]' % (kind, kind, i), "size = Vector3(%g, %g, 1)" % (hx1 - hx0, high), ""]
    for i, v in enumerate(L.get("villagers", [])):
        pts = ", ".join("0, 0, 0, 0, 0, 0, %g, 0, %g" % p for p in v["path"])
        o += ['[sub_resource type="Curve3D" id="Curve_%d"]' % i, "_data = {", '"points": PackedVector3Array(%s),' % pts,
              '"tilts": PackedFloat32Array(%s)' % ", ".join("0" for _ in v["path"]), "}", "point_count = %d" % len(v["path"]), ""]

    o += ['[node name="%s" type="Node3D" node_paths=PackedStringArray("start", "goal", "grid")]' % L["node"],
          "editor_description = " + q("%s. %s Generated by tools/make_level.py from tools/level_maps.py: edit the layout there, not here." % (L["title"], " ".join(L["notes"]))),
          'script = ExtResource("1_level")', "level_number = %d" % L["num"], "level_title = " + q(L["title"])]
    if L.get("story"):
        st = L["story"]
        o += ["act_kicker = " + q(st["kicker"]), "act_title = " + q(st["title"]), "act_text = " + q(st["text"]), 'act_art = ExtResource("act_art")']
    o.append("par_sun_turns = %d" % L.get("par", 0))
    o.append("min_sun_turns = %d" % L.get("min_turns", L.get("par", 0)))
    if L.get("sun_fixed"): o.append("sun_steerable = false")
    if L.get("sun_lesson"): o += ["sun_lesson = true", "sun_lesson_point = Vector3(%g, 0, %g)" % L["sun_lesson"]]
    if L.get("hint"): o.append("hint = " + q(L["hint"]))
    if village: o.append('music = ExtResource("9_music")')
    for k, v in L.get("sun", {}).items():
        o.append("%s = %g" % (k, v))
    for k, v in L.get("extra", {}).items():
        o.append("%s = %s" % (k, v))
    if L.get("tutorial"):
        o.append("tutorial_steps = PackedStringArray(%s)" % ", ".join(q(t) for t in L["tutorial"]))
    if L.get("tutorial_time"): o.append("tutorial_step_time = %g" % L["tutorial_time"])
    if L.get("guide"): o.append("guide = PackedStringArray(%s)" % ", ".join(q(g) for g in L["guide"]))
    o.append("camera_rail = PackedVector3Array(%s)" % ", ".join("%.2f, 0, %.2f" % p for p in camera_rail(L)))
    o += ['start = NodePath("Start")', 'goal = NodePath("Goal")', 'grid = NodePath("ShadeGrid")', "",
          '[node name="Ground" type="StaticBody3D" parent="."]', "collision_layer = 1", "collision_mask = 0", "",
          ]
    for i in range(nx):
        for j in range(nz):
            o += ['[node name="Floor_%d_%d" type="MeshInstance3D" parent="Ground"]' % (i, j),
                  "transform = " + xf(cx - W / 2 + (i + 0.5) * tw, cz - D / 2 + (j + 0.5) * td, 0, -0.1), "cast_shadow = 0",
                  'mesh = SubResource("Mesh_floor")', 'surface_material_override/0 = ExtResource("5_street")', ""]
    for name, mesh, ax, az in [("N", "ns", 0, -1), ("S", "ns", 0, 1), ("W", "we", -1, 0), ("E", "we", 1, 0)]:
        o += ['[node name="Apron%s" type="MeshInstance3D" parent="Ground"]' % name,
              "transform = " + xf(cx + ax * (W + APRON) / 2, cz + az * (D + APRON) / 2, 0, -0.13), "cast_shadow = 0",
              'mesh = SubResource("Mesh_apron_%s")' % mesh, 'surface_material_override/0 = ExtResource("6_yard")', ""]
    o += ['[node name="GroundShape" type="CollisionShape3D" parent="Ground"]', "transform = " + xf(cx, cz, 0, -0.1),
          'shape = SubResource("Shape_ground")', "",
          '[node name="Yards" type="MultiMeshInstance3D" parent="."]', "cast_shadow = 0",
          'material_override = ExtResource("6_yard")', 'multimesh = SubResource("MM_yards")', "",
          '[node name="Blocks" type="StaticBody3D" parent="."]', "collision_layer = 4", "collision_mask = 0", ""]
    for i, b in enumerate(blocks):
        o += ['[node name="Block_%d" type="CollisionShape3D" parent="Blocks"]' % i,
              "transform = " + xf((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, 0, 1.0), 'shape = SubResource("Block_%d")' % i, ""]
    o += ['[node name="ShadeGrid" type="Node3D" parent="."]', "transform = " + xf(x0, z1), 'script = ExtResource("2_grid")',
          "size = Vector2(%g, %g)" % (W, D), "cell_size = 0.4", "max_hop_distance = %g" % L.get("run", 1)] + (["ignore_sun = true"] if hills else []) + ["",   # run: how wide a strip of sun he may run over
          '[node name="Start" type="Marker3D" parent="."]', "transform = " + xf(*L["start"]), "",
          '[node name="Goal" parent="." instance=ExtResource("4_goal")]', "transform = " + xf(*L["goal"]), "",
          '[node name="Props" type="Node3D" parent="."]', ""]
    for k, name, t, extra in items:
        o += ['[node name="%s" parent="Props" instance=ExtResource("p_%s")]' % (name, k), "transform = " + t] + extra + [""]
    if fence_buf:
        o += ['[node name="Fences" type="MultiMeshInstance3D" parent="Props"]', "cast_shadow = 0", 'multimesh = SubResource("MM_fences")', ""]
    if hills:
        o += ['[node name="Hills" type="StaticBody3D" parent="."]', "transform = " + xf(0, hills["z"]), "collision_layer = 8", "collision_mask = 0", ""]
        for i, (hx0, hx1, high) in enumerate(hills["boxes"]):
            at = "transform = " + xf((hx0 + hx1) / 2, 0, 0, high / 2)
            o += ['[node name="Shape%d" type="CollisionShape3D" parent="Hills"]' % i, at, 'shape = SubResource("Hill_BoxShape3D_%d")' % i, "",
                  '[node name="Shade%d" type="MeshInstance3D" parent="Hills"]' % i, at, "cast_shadow = 3", 'mesh = SubResource("Hill_BoxMesh_%d")' % i, ""]
    if L.get("villagers"):
        o += ['[node name="Villagers" type="Node3D" parent="."]', ""]
        for i, v in enumerate(L.get("villagers", [])):
            n = v.get("name", "Villager%d" % (i + 1))
            o += ['[node name="%sPatrol" type="Path3D" parent="Villagers"]' % n, 'curve = SubResource("Curve_%d")' % i, "",
                  '[node name="%s" parent="Villagers" node_paths=PackedStringArray("patrol_path") instance=ExtResource("8_villager")]' % n,
                  "transform = " + xf(*v["path"][0]), 'patrol_path = NodePath("../%sPatrol")' % n]
            o += ["%s = %s" % kv for kv in v["set"].items()] + [""]
    for i, (gx, gz, gw, kx, kz, *yaw) in enumerate(L.get("gates", [])):   # gate x, z, width, crystal x, z[, 90 = across an east-west street]
        crystal = (gz - kz, kx - gx) if yaw else (kx - gx, kz - gz)   # in the gate's own axes
        o += ['[node name="SunGate%d" parent="." instance=ExtResource("8_gate")]' % (i + 1), "transform = " + xf(gx, gz, *yaw),
              "width = %g" % gw, "crystal_position = Vector3(%g, 0, %g)" % crystal, ""]
    for i, p in enumerate(L.get("keys", [])):
        o += ['[node name="Key%d" parent="." instance=ExtResource("8_key")]' % (i + 1), "transform = " + xf(*p), ""]
    if L.get("bat"):
        o += ['[node name="LostBat" parent="." instance=ExtResource("7_bat")]', "transform = " + xf(*L["bat"]), ""]
    for i, p in enumerate(L["drops"]):
        o += ['[node name="Drop%d" parent="." instance=ExtResource("7_drop")]' % (i + 1), "transform = " + xf(*p), ""]
    for i, p in enumerate(crows(L)):
        o += ['[node name="Crow%d" parent="." instance=ExtResource("7_crow")]' % (i + 1), "transform = " + xf(*p), ""]
    for i, (x, z, dx, dz) in enumerate(cats(L)):   # where it sits, and how far it runs: out of sight
        o += ['[node name="Cat%d" parent="." instance=ExtResource("7_cat")]' % (i + 1), "transform = " + xf(x, z), "run = Vector3(%g, 0, %g)" % (dx, dz), ""]
    o += ['[node name="Game" parent="." instance=ExtResource("3_game")]', "",
          '[node name="ShadowRunFeature" parent="Game" node_paths=PackedStringArray("level")]', 'level = NodePath("../..")', ""]
    o += ['[node name="Backdrop" parent="Game"]', "transform = " + xf(L["goal"][0], z0 - APRON)] + (['surface_material_override/0 = ExtResource("9_hills")'] if evening != "orange" else []) + [""]   # where the ground ends
    if evening != "orange":
        o += ['[node name="WorldEnvironment" parent="Game"]', 'environment = ExtResource("9_env")', "",
              '[node name="SunRig" parent="Game"]', "sun_color = Color(%g, %g, %g, 1)" % sun, "sun_energy = %g" % energy, ""]
    o += ['[editable path="Game"]', ""]   # without it the export drops all of the above: the hills stood at the start, no evening colours
    return "\n".join(o)

if __name__ == "__main__":
    want = [int(a) for a in sys.argv[1:]] or [L["num"] for L in M.LEVELS if L["num"] > 0]
    for L in M.LEVELS:
        if L["num"] in want:
            path = os.path.join(ROOT, "game/scenes/gameplay/shadow_run/levels", L["node"] + ".tscn")
            open(path, "w", encoding="utf-8", newline="\n").write(build(L))
            print("wrote %s (%d: %s)" % (path, L["num"], L["title"]))
