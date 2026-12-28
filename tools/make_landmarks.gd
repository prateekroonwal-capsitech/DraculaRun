extends SceneTree
## Builds the landmarks of levels 1 to 6 as static scenes in props/landmarks/: bent tubes, turned shapes, plates, and cut-out
## pictures from vfx/street_signs.png (painted by tools/paint_ui/street.py; UV below is its table SPOTS).
## After a change:  godot --headless --path . --script res://tools/make_landmarks.gd
## then tools/merge_props.gd, then python tools/make_level.py. Metres; origin on the ground, +z is towards the camera.
## What stands on the ground has a ShadowCaster that follows the model: his shade must be where the picture shows it.

const OUT := "res://game/scenes/gameplay/shadow_run/props/landmarks/"
const MAT := "res://game/assets/materials/"
const LIFE := "res://game/scenes/gameplay/shadow_run/props/life/"
const UV := {"poster": Rect2(0, 0, 300, 390), "back_soon": Rect2(304, 0, 500, 250), "soup": Rect2(304, 254, 420, 170), "bread": Rect2(304, 428, 420, 210),
	"garlic": Rect2(828, 0, 150, 420), "cape": Rect2(0, 394, 300, 390), "shirt": Rect2(304, 642, 250, 220), "johns": Rect2(558, 642, 200, 330),
	"sheet": Rect2(762, 428, 256, 262), "socks": Rect2(762, 694, 256, 170)}

var _root: Node3D
var _shade: StaticBody3D

func _initialize() -> void:
	var bad := 0
	for make: Callable in [_crooked_tree, _washing.bind("washing_line", [["sheet", 1.3, 0.9], ["shirt", 1.05, 2.3], ["socks", 1.0, 3.6]]),
			_washing.bind("washing_cape", [["cape", 1.5, 1.0], ["johns", 0.8, 2.4], ["shirt", 1.0, 3.5]]), _watch_hut, _fountain, _key_sign, _bread_sign, _gargoyle]:
		make.call()
		if _shade and _shade.get_child_count() == 0:
			_shade.free()
		for n in _root.find_children("*", "", true, false):
			if n.owner == null:
				n.owner = _root
		var packed := PackedScene.new()
		bad += packed.pack(_root)
		bad += ResourceSaver.save(packed, OUT + _root.name + ".tscn")
		print("make_landmarks: ", _root.name)
		_root.free()
	quit(bad)

func _start(name: String, says: String) -> void:
	_root = Node3D.new()
	_root.name = name
	_root.editor_description = says + " Built by tools/make_landmarks.gd: change it there."
	_shade = StaticBody3D.new()
	_shade.name = "ShadowCaster"
	_shade.collision_layer = 8
	_shade.collision_mask = 0
	_root.add_child(_shade)

func _at(p: Vector3, turn := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), p)

func _part(mesh: Mesh, material: String, xf := Transform3D.IDENTITY, casts := true, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Part%d" % _root.find_children("*", "MeshInstance3D", true, false).size()
	mi.mesh = mesh
	mi.set_surface_override_material(0, load(MAT + material + ".tres"))
	mi.transform = xf
	if not casts:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else _root).add_child(mi, true)
	return mi

func _solid(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Shape%d" % _shade.get_child_count()
	cs.shape = shape
	cs.transform = xf
	_shade.add_child(cs, true)

# ── Shapes ────────────────────────────────────────────────────────────────

func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

func _ball(r: float, sides := 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = 2.0 * r
	m.radial_segments = sides
	m.rings = sides / 2
	return m

## A crumpled clump of leaves, about `r` big, each one different.
func _leaves(r: float, number: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = 1.3
	var ball := _ball(1.0, 11).get_mesh_arrays()
	var at: PackedVector3Array = ball[Mesh.ARRAY_VERTEX]
	for i in at.size():
		at[i] *= r * (1.0 + 0.75 * noise.get_noise_3dv(at[i]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat faces: leaves, not a balloon
	for i: int in ball[Mesh.ARRAY_INDEX]:
		st.set_uv(ball[Mesh.ARRAY_TEX_UV][i])
		st.add_vertex(at[i])
	st.generate_normals()
	return st.commit()

func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s

func _round_shape(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return s

func _ball_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s

## A capsule from a to b.
func _solid_limb(a: Vector3, b: Vector3, r: float) -> void:
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = a.distance_to(b) + 2.0 * r
	_solid(s, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5))

## A bent round limb through `points`, as thick as `radii` (m) at each.
func _tube(points: PackedVector3Array, radii: PackedFloat32Array, sides := 7, steps := 3) -> ArrayMesh:
	var p := PackedVector3Array()
	var r := PackedFloat32Array()
	for i in points.size() - 1:
		for k in steps:
			var t := float(k) / steps
			p.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], t))
			r.append(lerpf(radii[i], radii[i + 1], t))
	p.append(points[-1])
	r.append(radii[-1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (p[1] - p[0]).normalized().cross(Vector3(0.31, 0.12, 0.94)).normalized()
	for i in p.size():
		var along := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		for k in sides:
			var a := TAU * k / sides
			var n := side * cos(a) + up * sin(a)
			st.set_normal(n)
			st.add_vertex(p[i] + n * r[i])
	for i in p.size() - 1:
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			for v in [a, a + sides, b, b, a + sides, b + sides]:
				st.add_index(v)
	for end in 2:   # the two ends
		var ring := (p.size() - 1) * sides if end else 0
		var n := (p[-1] - p[-2]).normalized() if end else (p[0] - p[1]).normalized()
		var first := p.size() * sides + end * sides
		for k in sides:
			var a := TAU * k / sides
			st.set_normal(n)
			st.add_vertex(p[-1 if end else 0] + (side * cos(a) + (p[-1] - p[-2]).normalized().cross(side) * sin(a)) * r[-1] if end else _ring_point(p, r, k, sides))
		for k in range(1, sides - 1):
			for v in ([first, first + k + 1, first + k] if end else [first, first + k, first + k + 1]):
				st.add_index(v)
	return st.commit()

func _ring_point(p: PackedVector3Array, r: PackedFloat32Array, k: int, sides: int) -> Vector3:
	var along := (p[1] - p[0]).normalized()
	var side := along.cross(Vector3(0.31, 0.12, 0.94)).normalized()
	var a := TAU * k / sides
	return p[0] + (side * cos(a) + along.cross(side) * sin(a)) * r[0]

## A shape turned on a wheel: `profile` = radius, height from the outside bottom to the top and in again.
func _turned(profile: PackedVector2Array, sides := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var d := (profile[i + 1] - profile[i]).normalized()
		for k in sides:
			for v: Array in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * v[1] / sides
				st.set_normal(Vector3(cos(a) * d.y, -d.x, sin(a) * d.y).normalized())
				st.add_vertex(Vector3(cos(a) * profile[v[0]].x, profile[v[0]].y, sin(a) * profile[v[0]].x))
	st.index()
	return st.commit()

func _disc(r: float, y: float) -> ArrayMesh:
	return _turned(PackedVector2Array([Vector2(r, y), Vector2(0.001, y)]))

func _ring(r: float, thick: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 18
	m.ring_segments = 8
	return m

## A flat shape `thick` deep, facing +z.
func _plate(outline: PackedVector2Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(outline)
	if (outline[tri[1]] - outline[tri[0]]).cross(outline[tri[2]] - outline[tri[0]]) > 0.0:
		tri.reverse()   # the engine draws clockwise corners
	for s: float in [1.0, -1.0]:
		for i in tri.size():
			var q := outline[tri[i if s > 0.0 else tri.size() - 1 - i]]
			st.set_normal(Vector3(0.0, 0.0, s))
			st.add_vertex(Vector3(q.x, q.y, s * thick * 0.5))
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(outline) else -1.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var n := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized() * -turn
		var c: Array[Vector3] = [Vector3(a.x, a.y, thick * 0.5), Vector3(b.x, b.y, thick * 0.5), Vector3(b.x, b.y, -thick * 0.5), Vector3(a.x, a.y, -thick * 0.5)]
		if (c[2] - c[0]).cross(c[1] - c[0]).dot(n) < 0.0:
			c.reverse()
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.add_vertex(c[k])
	return st.commit()

## A cut-out picture `width` wide whose middle is at the origin; `wave` metres of cloth folds.
func _picture(name: String, width: float, wave := 0.0) -> ArrayMesh:
	var uv: Rect2 = UV[name]
	var h := width * uv.size.y / uv.size.x
	var nx := 6 if wave > 0.0 else 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var u := (i + c.x) / nx
			var deep := wave * (0.35 + 0.65 * c.y)
			st.set_normal(Vector3(-cos(u * 9.0) * deep * 3.0, 0.35, 1.0).normalized())
			st.set_uv((uv.position + uv.size * Vector2(u, c.y)) / 1024.0)
			st.add_vertex(Vector3((u - 0.5) * width, (0.5 - c.y) * h, sin(u * 9.0) * deep))
	return st.commit()

# ── The landmarks ─────────────────────────────────────────────────────────

## Level 1. Joke: a "Wanted" poster by somebody who can't draw.
func _crooked_tree() -> void:
	_start("crooked_tree", "Old crooked tree, 6 m, for the left wall of a street: 2.7 m wide, it leans towards the camera, so it never hides him. An owl on the long branch looks after Dracula, leaves fall when he passes.")
	var tree := Node3D.new()   # turned as one; tools/merge_props.gd bakes it in
	tree.name = "Tree"
	tree.rotation_degrees.y = -60.0
	_root.add_child(tree)
	var turn := tree.basis
	var trunk := PackedVector3Array([Vector3(0, -0.05, 0), Vector3(-0.12, 0.9, 0.05), Vector3(0.18, 1.8, 0), Vector3(-0.02, 2.7, -0.05), Vector3(0.35, 3.5, 0), Vector3(0.85, 4.2, 0.05), Vector3(0.75, 4.9, 0), Vector3(1.05, 5.5, -0.05)])
	_part(_tube(trunk, [0.46, 0.33, 0.28, 0.25, 0.2, 0.15, 0.1, 0.03], 9), "bark", Transform3D.IDENTITY, true, tree)
	_solid_limb(turn * Vector3(-0.02, 0.3, 0.02), turn * Vector3(0.1, 1.75, 0), 0.31)
	_solid_limb(turn * Vector3(0.14, 1.9, 0), turn * Vector3(0.05, 2.75, -0.03), 0.25)
	_solid_limb(turn * Vector3(0.05, 2.9, -0.03), turn * Vector3(0.82, 4.2, 0.04), 0.17)
	_solid_limb(turn * Vector3(0.82, 4.3, 0.04), turn * Vector3(0.98, 5.4, -0.04), 0.09)
	for to: Vector3 in [Vector3(0.8, 0, 0.35), Vector3(-0.62, 0, 0.5), Vector3(0.25, 0, 0.8), Vector3(-0.55, 0, -0.5), Vector3(0.65, 0, -0.45)]:
		_part(_tube([Vector3(0, 0.36, 0) + to * 0.18, to * 0.55 + Vector3(0, 0.15, 0), to], [0.2, 0.13, 0.03], 6), "bark", Transform3D.IDENTITY, true, tree)
	for b: Array in [
			[[Vector3(0.05, 2.3, 0.05), Vector3(0.6, 2.65, 0.25), Vector3(1.15, 2.6, 0.35), Vector3(1.6, 2.95, 0.3), Vector3(1.95, 3.0, 0.35)], [0.16, 0.12, 0.1, 0.06, 0.02]],
			[[Vector3(1.15, 2.6, 0.35), Vector3(1.4, 2.35, 0.5), Vector3(1.75, 2.3, 0.55)], [0.05, 0.035, 0.012]],
			[[Vector3(0.05, 3.0, -0.05), Vector3(-0.45, 3.5, 0.1), Vector3(-0.55, 4.1, 0.05), Vector3(-0.85, 4.6, 0.1), Vector3(-0.8, 5.1, 0.1)], [0.15, 0.11, 0.08, 0.05, 0.015]],
			[[Vector3(-0.55, 4.1, 0.05), Vector3(-0.2, 4.5, 0.15), Vector3(-0.25, 4.95, 0.1)], [0.05, 0.035, 0.012]],
			[[Vector3(0.6, 3.9, 0.02), Vector3(1.2, 4.05, 0.15), Vector3(1.6, 4.5, 0.1), Vector3(2.1, 4.55, 0.15), Vector3(2.35, 4.95, 0.1)], [0.13, 0.1, 0.07, 0.045, 0.015]],
			[[Vector3(1.6, 4.5, 0.1), Vector3(1.9, 4.2, 0.25), Vector3(2.25, 4.15, 0.3)], [0.05, 0.035, 0.012]],
			[[Vector3(0.8, 4.6, 0), Vector3(0.3, 5.0, -0.3), Vector3(0.2, 5.5, -0.35), Vector3(-0.15, 5.8, -0.3)], [0.1, 0.07, 0.045, 0.012]]]:
		_part(_tube(PackedVector3Array(b[0]), PackedFloat32Array(b[1]), 6), "bark", Transform3D.IDENTITY, true, tree)
		var p: Array = b[0]
		if p.size() > 3:
			_solid_limb(turn * (p[0] as Vector3), turn * (p[2] as Vector3), 0.1)
	for l: Array in [[Vector3(2.35, 5.0, 0.1), 0.46], [Vector3(2.2, 4.25, 0.3), 0.33], [Vector3(-0.8, 5.15, 0.1), 0.46], [Vector3(-0.25, 5.0, 0.1), 0.34],
			[Vector3(1.05, 5.6, -0.05), 0.52], [Vector3(-0.1, 5.85, -0.3), 0.4], [Vector3(1.55, 4.8, 0.05), 0.38]]:
		for k in 2:   # a big clump and a small one on its shoulder
			var a: float = l[1] * 40.0
			_part(_leaves(l[1] * (1.3 if k == 0 else 0.8), roundi(l[1] * 100.0) + k), "leaves_rust",
				_at(l[0] + Vector3(cos(a), 0.7, sin(a)) * l[1] * k, Vector3(0.0, a, 0.0), Vector3(1.0, 0.72, 0.9)), true, tree)
		_solid(_ball_shape(l[1]), _at(turn * (l[0] as Vector3)))
	_part(_picture("poster", 0.92), "street_signs", _at(Vector3(0.02, 1.46, 0.4), Vector3(-0.06, 0.0, 0.09)), false)
	var owl: Node3D = load(LIFE + "Owl.tscn").instantiate()
	owl.position = Vector3(0.24, 2.7, 1.1)
	_root.add_child(owl)
	_pass_by(Vector3(1.4, 1.0, 0.6), 2.4, [], Vector3(0.4, 4.6, 0.7))

## Level 2. Between two houses 9 m apart. Joke: one of the capes is his.
func _washing(name: String, things: Array) -> void:
	_start(name, "Washing on a line across a 9 m street, 4.2 to 4.7 m up; it rocks when Dracula passes. No shade: hang it where the street is dark.")
	_part(_tube([Vector3(-4.5, 4.75, 0), Vector3(-1.5, 4.42, 0), Vector3(1.5, 4.36, 0), Vector3(4.5, 4.75, 0)], [0.022, 0.022, 0.022, 0.022], 4, 5), "canvas", Transform3D.IDENTITY, false)
	var rock := Node3D.new()
	rock.name = "Washing"
	rock.position.y = 4.4
	_root.add_child(rock)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Array in things:
		var uv: Rect2 = UV[t[0]]
		var h: float = t[1] * uv.size.y / uv.size.x
		var line := 0.35 * pow(absf(t[2]) / 4.5, 2.0) - 0.02
		st.append_from(_picture(t[0], t[1], 0.05), 0, _at(Vector3(t[2], line - h * 0.5 + 0.06, 0.0), Vector3(0.0, 0.0, 0.05 if t[2] > 2.5 else 0.0)))
	_part(st.commit(), "street_signs", Transform3D.IDENTITY, false, rock)
	_pass_by(Vector3(0, 1.0, 0), 4.0, [rock])

## Level 3. Joke: what is in the pot.
func _watch_hut() -> void:
	_start("watch_hut", "The watchman's hut, 1.9 x 1.6 m, 3 m high, with a pot of garlic soup on the fire to its left. Solid: he can't go in.")
	_part(_box(Vector3(2.0, 0.12, 1.7)), "village/stone_base", _at(Vector3(0, 0.06, 0)))
	for x: float in [-0.87, 0.87]:
		for z: float in [-0.7, 0.7]:
			_part(_box(Vector3(0.14, 2.1, 0.14)), "timber", _at(Vector3(x, 1.15, z)))
		_part(_box(Vector3(0.07, 1.25, 1.3)), "village/timber_dark", _at(Vector3(x, 0.75, 0)))
	_part(_box(Vector3(1.64, 1.95, 0.07)), "village/timber_dark", _at(Vector3(0, 1.1, -0.7)))
	_part(_box(Vector3(1.64, 0.8, 0.07)), "village/timber_dark", _at(Vector3(0, 0.52, 0.7)))
	_part(_box(Vector3(1.95, 0.09, 0.34)), "timber", _at(Vector3(0, 0.96, 0.74)))
	_part(_box(Vector3(1.9, 0.12, 0.14)), "timber", _at(Vector3(0, 2.2, 0.7)))
	var roof := PrismMesh.new()
	roof.size = Vector3(2.6, 0.95, 2.1)
	_part(roof, "village/thatch", _at(Vector3(0, 2.7, 0)))
	_part(_box(Vector3(0.2, 0.05, 0.2)), "iron", _at(Vector3(0.55, 1.95, 0.72)), false)
	_part(_box(Vector3(0.15, 0.22, 0.15)), "village/lamp_glass", _at(Vector3(0.55, 1.81, 0.72)), false)
	_part(_box(Vector3(0.2, 0.05, 0.2)), "iron", _at(Vector3(0.55, 1.68, 0.72)), false)
	_part(_picture("soup", 1.55), "street_signs", _at(Vector3(-0.05, 2.42, 1.1)), false)
	_part(_picture("garlic", 0.36), "street_signs", _at(Vector3(-0.88, 1.5, 0.82)), false)
	# the pot
	var pot := Vector3(-1.75, 0, 0.75)
	for a: float in [0.5, 2.6, 4.7]:
		_part(_tube([pot + Vector3(cos(a) * 0.62, 0, sin(a) * 0.5), pot + Vector3(cos(a) * 0.03, 1.6, sin(a) * 0.03)], [0.045, 0.035], 5, 1), "timber")
	_part(_tube([pot + Vector3(0, 0.8, 0), pot + Vector3(0, 1.55, 0)], [0.018, 0.018], 4, 1), "iron", Transform3D.IDENTITY, false)
	_part(_turned([Vector2(0.02, 0.28), Vector2(0.24, 0.3), Vector2(0.39, 0.44), Vector2(0.42, 0.62), Vector2(0.35, 0.8), Vector2(0.4, 0.87), Vector2(0.34, 0.87), Vector2(0.3, 0.78)]), "iron", _at(pot))
	_part(_disc(0.33, 0.8), "village/hay", _at(pot), false)
	_part(_tube([pot + Vector3(0.05, 0.75, 0), pot + Vector3(0.3, 1.2, 0.12)], [0.025, 0.02], 5, 1), "timber", Transform3D.IDENTITY, false)
	for a: float in [0.2, 1.3, 2.4]:
		_part(_tube([pot + Vector3(cos(a), 0.12, sin(a)) * Vector3(0.34, 1, 0.34), pot + Vector3(-cos(a) * 0.34, 0.1, -sin(a) * 0.34)], [0.055, 0.055], 5, 1), "timber", Transform3D.IDENTITY, false)
	for f: Array in [[Vector3(0.05, 0.12, 0.2), 0.3], [Vector3(-0.16, 0.12, 0.14), 0.22], [Vector3(0.2, 0.12, 0.05), 0.2]]:
		_part(_tube([pot + f[0], pot + f[0] + Vector3(0.03, f[1] * 0.5, 0), pot + f[0] + Vector3(-0.02, f[1], 0)], [0.075, 0.06, 0.004], 5, 1), "village/lamp_glass", Transform3D.IDENTITY, false)
	var glow := PlaneMesh.new()
	glow.size = Vector2(3.4, 2.8)
	_part(glow, "village/light_pool", _at(pot + Vector3(0.1, 0.02, 0.35)), false)
	_solid(_box_shape(Vector3(2.0, 1.0, 1.7)), _at(Vector3(0, 0.5, 0)))
	_solid(_box_shape(Vector3(1.74, 1.1, 0.1)), _at(Vector3(0, 1.55, -0.7)))
	for x: float in [-0.87, 0.87]:
		_solid(_box_shape(Vector3(0.14, 1.2, 0.14)), _at(Vector3(x, 1.6, 0.7)))
		_solid(_box_shape(Vector3(0.07, 0.4, 1.3)), _at(Vector3(x, 1.18, 0)))
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([Vector3(-1.3, 2.225, -1.05), Vector3(1.3, 2.225, -1.05), Vector3(0, 3.175, -1.05), Vector3(-1.3, 2.225, 1.05), Vector3(1.3, 2.225, 1.05), Vector3(0, 3.175, 1.05)])
	_solid(hull, Transform3D.IDENTITY)
	_solid(_round_shape(0.42, 0.87), _at(pot + Vector3(0, 0.435, 0)))
	_steam(pot + Vector3(0, 0.95, 0))

## Level 4.
func _fountain() -> void:
	_start("fountain", "Stone fountain, 2.5 m wide, 2.5 m high. Solid.")
	_part(_turned([Vector2(1.28, 0), Vector2(1.28, 0.1), Vector2(1.17, 0.15), Vector2(1.17, 0.5), Vector2(1.28, 0.55), Vector2(1.28, 0.68), Vector2(1.05, 0.68), Vector2(1.03, 0.5)], 18), "village/well_stone")
	_part(_disc(1.05, 0.56), "water_light", Transform3D.IDENTITY, false)
	_part(_turned([Vector2(0.34, 0.5), Vector2(0.2, 0.68), Vector2(0.15, 1.2), Vector2(0.25, 1.38), Vector2(0.62, 1.52), Vector2(0.72, 1.68), Vector2(0.72, 1.76), Vector2(0.6, 1.76), Vector2(0.5, 1.68)], 14), "village/well_stone")
	_part(_disc(0.62, 1.71), "water_light", Transform3D.IDENTITY, false)
	_part(_turned([Vector2(0.14, 1.68), Vector2(0.1, 2.0), Vector2(0.2, 2.12), Vector2(0.23, 2.28), Vector2(0.15, 2.44), Vector2(0.02, 2.52)], 10), "village/well_stone")
	for k in 6:
		var a := TAU * k / 6.0 + 0.35
		var d := Vector3(cos(a), 0, sin(a))
		_part(_tube([d * 0.68 + Vector3(0, 1.74, 0), d * 0.84 + Vector3(0, 1.62, 0), d * 0.92 + Vector3(0, 1.1, 0), d * 0.94 + Vector3(0, 0.55, 0)], [0.05, 0.045, 0.035, 0.05], 5, 2), "water_light", Transform3D.IDENTITY, false)
	_solid(_round_shape(1.27, 0.68), _at(Vector3(0, 0.34, 0)))
	_solid(_round_shape(0.18, 1.8), _at(Vector3(0, 1.5, 0)))
	_solid(_round_shape(0.68, 0.24), _at(Vector3(0, 1.64, 0)))
	var drops := _particles("Drops", 14, 0.5, Color(0.8, 0.88, 1.0, 0.85))
	drops.position.y = 0.62
	var m := drops.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.96
	m.emission_ring_inner_radius = 0.86
	m.emission_ring_height = 0.0
	m.direction = Vector3.UP
	m.spread = 35.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.3
	m.gravity = Vector3(0, -5.0, 0)
	m.scale_min = 0.05
	m.scale_max = 0.1

## Level 5: on the wall left of a street (the wall is x 0). Joke: when he opens again.
func _key_sign() -> void:
	_start("key_sign", "The locksmith's sign, a golden key 1.9 m long over the street, from the wall at x 0 to x 2. No shade.")
	_part(_tube([Vector3(-0.1, 4.0, 0), Vector3(2.15, 4.0, 0)], [0.05, 0.035], 6, 1), "iron", Transform3D.IDENTITY, false)
	_part(_tube([Vector3(-0.05, 3.2, 0), Vector3(0.35, 3.3, 0), Vector3(0.75, 3.55, 0), Vector3(0.95, 3.95, 0)], [0.035, 0.035, 0.035, 0.035], 5), "iron", Transform3D.IDENTITY, false)
	var rock := Node3D.new()
	rock.name = "Key"
	rock.position.y = 4.0
	_root.add_child(rock)
	_part(_ring(0.34, 0.085), "gold", _at(Vector3(1.72, -0.72, 0), Vector3(PI * 0.5, 0, 0)), false, rock)
	_part(_tube([Vector3(1.38, -0.72, 0), Vector3(0.12, -0.72, 0)], [0.085, 0.075], 8, 1), "gold", Transform3D.IDENTITY, false, rock)
	for b: Array in [[-1.3, 0.24, 0.1], [-1.14, 0.2, 0.07]]:
		_part(_box(Vector3(b[2], b[1], 0.24)), "gold", _at(Vector3(-b[0], -0.72, 0)), false, rock)
	for b: Array in [[-0.2, 0.42, 0.15], [-0.45, 0.3, 0.13], [-0.32, 0.18, 0.2]]:
		_part(_box(Vector3(b[2], b[1], 0.1)), "gold", _at(Vector3(-b[0], -0.74 - b[1] * 0.5, 0)), false, rock)
	for x: float in [1.72, 0.75]:
		_part(_tube([Vector3(x, 0, 0), Vector3(x, -0.66 if x < 1.0 else -0.36, 0)], [0.02, 0.02], 4, 1), "iron", Transform3D.IDENTITY, false, rock)
	_part(_picture("back_soon", 1.75), "street_signs", _at(Vector3(0.98, -1.62, 0.02)), false, rock)
	_pass_by(Vector3(2.0, 1.0, 0.5), 3.6, [rock])

## Level 4, flat on a wall behind it (z 0). Joke: the baker is prepared.
func _bread_sign() -> void:
	_start("bread_sign", "The baker's board and garlic on both sides of his door, flat on the wall behind z 0. No shade.")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_picture("bread", 2.0), 0, _at(Vector3(0, 2.75, 0)))
	for x: float in [-1.35, 1.35]:
		st.append_from(_picture("garlic", 0.42), 0, _at(Vector3(x, 1.7, 0)))
	_part(st.commit(), "street_signs", Transform3D.IDENTITY, false)

## Level 6. Joke: somebody has moved in on its head.
func _gargoyle() -> void:
	_start("gargoyle", "Big gargoyle on a plinth, 6 m to the tips of its wings, a crow's nest on its head. Solid; its shadow is a safe pivot for turning the sun.")
	_part(_box(Vector3(2.4, 1.8, 2.4)), "stone_trim", _at(Vector3(0, 0.9, 0)))
	_part(_box(Vector3(2.0, 0.3, 2.0)), "stone_trim", _at(Vector3(0, 1.95, 0)))
	_solid(_box_shape(Vector3(2.4, 1.8, 2.4)), _at(Vector3(0, 0.9, 0)))
	_solid(_box_shape(Vector3(2.0, 0.3, 2.0)), _at(Vector3(0, 1.95, 0)))
	const S := "gargoyle_stone"
	_part(_ball(1.0, 14), S, _at(Vector3(0, 2.8, -0.08), Vector3.ZERO, Vector3(0.8, 0.7, 0.75)))
	_part(_tube([Vector3(0, 2.6, -0.1), Vector3(0, 3.5, 0), Vector3(0, 4.15, 0.12), Vector3(0, 4.5, 0.2)], [0.66, 0.6, 0.5, 0.34], 12), S)
	_part(_ball(1.0, 14), S, _at(Vector3(0, 4.78, 0.34), Vector3.ZERO, Vector3(0.46, 0.44, 0.48)))
	_part(_ball(1.0, 10), S, _at(Vector3(0, 4.6, 0.76), Vector3.ZERO, Vector3(0.3, 0.2, 0.28)))
	_part(_box(Vector3(0.72, 0.12, 0.2)), S, _at(Vector3(0, 4.97, 0.72), Vector3(0.35, 0, 0)))
	for s: float in [-1.0, 1.0]:
		_part(_tube([Vector3(s * 0.34, 4.85, 0.25), Vector3(s * 0.6, 5.0, 0.15), Vector3(s * 0.85, 5.2, 0.0)], [0.17, 0.13, 0.015], 6), S)   # ears
		_part(_tube([Vector3(s * 0.2, 5.1, 0.4), Vector3(s * 0.34, 5.42, 0.3), Vector3(s * 0.24, 5.72, 0.42)], [0.1, 0.07, 0.01], 6), "stone_trim")   # horns
		_part(_ball(0.09, 8), "lantern_red", _at(Vector3(s * 0.18, 4.82, 0.75)), false)
		_part(_tube([Vector3(s * 0.12, 4.52, 0.98), Vector3(s * 0.12, 4.3, 1.0)], [0.05, 0.005], 5, 1), "canvas", Transform3D.IDENTITY, false)
		_part(_tube([Vector3(s * 0.48, 4.1, 0.15), Vector3(s * 0.76, 3.45, 0.5), Vector3(s * 0.55, 2.75, 0.85), Vector3(s * 0.48, 2.2, 0.92)], [0.24, 0.2, 0.17, 0.15], 8), S)
		_part(_ball(1.0, 8), S, _at(Vector3(s * 0.48, 2.17, 1.0), Vector3.ZERO, Vector3(0.22, 0.12, 0.26)))
		_part(_tube([Vector3(s * 0.5, 2.7, -0.1), Vector3(s * 0.86, 3.05, 0.4), Vector3(s * 0.8, 2.25, 0.55)], [0.36, 0.33, 0.17], 8), S)
		_part(_ball(1.0, 8), S, _at(Vector3(s * 0.8, 2.17, 0.75), Vector3.ZERO, Vector3(0.21, 0.12, 0.32)))
		var wing := PackedVector2Array([Vector2(0.2, 4.3), Vector2(0.55, 5.1), Vector2(1.2, 6.0), Vector2(1.42, 5.4), Vector2(2.0, 5.2), Vector2(1.66, 4.75), Vector2(1.85, 4.15), Vector2(1.42, 4.05), Vector2(1.2, 3.45), Vector2(0.8, 3.7), Vector2(0.35, 3.2)])
		var core := PackedVector2Array([Vector2(0.25, 4.3), Vector2(0.62, 5.05), Vector2(1.18, 5.8), Vector2(1.72, 5.15), Vector2(1.64, 4.3), Vector2(1.15, 3.65), Vector2(0.4, 3.35)])
		var back := Transform3D(Basis(Vector3.UP, s * 0.22), Vector3(0, 0, -0.3))
		for i in wing.size():
			wing[i].x *= s
		_part(_plate(wing, 0.1), S, back)
		for tip: Vector2 in [Vector2(1.2, 6.0), Vector2(2.0, 5.2), Vector2(1.85, 4.15), Vector2(1.2, 3.45)]:
			_part(_tube([Vector3(s * 0.25, 4.25, 0.06), Vector3(s * tip.x * 0.55 + s * 0.05, lerpf(4.25, tip.y, 0.55) + 0.12, 0.09), Vector3(s * tip.x, tip.y, 0.02)], [0.1, 0.07, 0.025], 5), S, back)
		var hull := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for c in core:
			pts.append(Vector3(s * c.x, c.y, 0.06))
			pts.append(Vector3(s * c.x, c.y, -0.06))
		hull.points = pts
		_solid(hull, back)
		_solid_limb(Vector3(s * 0.76, 3.45, 0.45), Vector3(s * 0.52, 2.4, 0.88), 0.16)
		_solid(_ball_shape(0.33), _at(Vector3(s * 0.78, 2.8, 0.3)))
	_part(_tube([Vector3(0, 2.4, -0.7), Vector3(0.75, 2.3, -1.0), Vector3(1.22, 1.95, -0.6), Vector3(1.3, 1.45, -0.1), Vector3(1.28, 1.2, 0.25)], [0.18, 0.13, 0.1, 0.07, 0.02], 7), S)
	_solid_limb(Vector3(0, 2.7, -0.08), Vector3(0, 4.1, 0.08), 0.56)
	_solid(_ball_shape(0.68), _at(Vector3(0, 2.8, -0.08)))
	_solid(_ball_shape(0.45), _at(Vector3(0, 4.78, 0.36)))
	for k in 3:
		_part(_ring(0.34 + 0.03 * k, 0.07), "village/hay", _at(Vector3(0, 5.2 + 0.07 * k, 0.26), Vector3(0.1 * (k - 1), k, 0.08)), false)
	var crow: Node3D = load(LIFE + "Crow.tscn").instantiate()
	crow.position = Vector3(0.02, 5.24, 0.26)
	(crow.get_node("Shape") as Node3D).position.y = -4.6   # he wakes it from the street
	_root.add_child(crow)
	_root.set_editable_instance(crow, true)

# ── Life ──────────────────────────────────────────────────────────────────

func _pass_by(at: Vector3, radius: float, swings: Array[Node3D], leaves_at := Vector3.INF) -> void:
	var area: Area3D = load(LIFE + "PassBy.tscn").instantiate()
	area.position = at
	_root.add_child(area)
	area.owner = _root
	area.set(&"radius", radius)
	for s in swings:
		s.owner = _root
	area.set(&"swings", swings)
	if leaves_at != Vector3.INF:
		var leaves := _particles("Leaves", 12, 3.0, Color(0.8, 0.34, 0.2))
		leaves.position = leaves_at
		leaves.one_shot = true
		leaves.emitting = false
		leaves.explosiveness = 0.55
		var m := leaves.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(1.3, 0.5, 0.4)
		m.direction = Vector3(0.4, -1, 0.3)
		m.spread = 40.0
		m.initial_velocity_min = 0.3
		m.initial_velocity_max = 0.9
		m.gravity = Vector3(0.25, -1.1, 0.1)
		m.scale_min = 0.07
		m.scale_max = 0.13
		leaves.owner = _root
		area.set(&"burst", leaves)

## Few and cheap, on the same material as the game's dust and smoke, so nothing new compiles.
func _particles(name: String, amount: int, life: float, color: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.amount = amount
	p.lifetime = life
	p.layers = 2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3, -5, -3), Vector3(6, 8, 6))
	var m := ParticleProcessMaterial.new()
	m.color = color
	p.process_material = m
	var q := QuadMesh.new()
	q.material = load(MAT + "fx_smoke.tres")
	p.draw_pass_1 = q
	_root.add_child(p)
	return p

func _steam(at: Vector3) -> void:
	var p := _particles("Steam", 5, 2.4, Color(0.86, 0.82, 0.9, 0.5))
	p.position = at
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.16
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 0.65
	m.gravity = Vector3(0.12, 0.1, 0)
	m.scale_min = 0.35
	m.scale_max = 0.6
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.25, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	ramp.width = 32
	m.color_ramp = ramp
