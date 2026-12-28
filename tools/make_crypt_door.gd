extends SceneTree
## Builds the crypt's fixed meshes for props/goal/CryptDoor.tscn: its walls with a pointed doorway, the stone arch round it,
## the lit room behind it, and the iron on the two door leaves. Re-run after changing a size:
##   godot --headless --path . --script res://tools/make_crypt_door.gd
## Metres, in the space of the scene's Crypt node: the ground is y 0, the front wall z FRONT.

const OUT := "res://game/scenes/gameplay/shadow_run/props/goal/"
const MAT := "res://game/assets/materials/"
const SIDE := 1.6       # half the crypt's width
const TOP := 3.4
const FRONT := 1.3
const HALF := 0.72      # half the doorway's width
const SPRING := 1.25    # height where the arch starts; its point is at 2.5
const BAND := 0.2       # width of the stone arch
const ROOM_END := -0.45 # z of the room's back wall: the wall of the house behind comes through at -0.6

# The room is lit by itself (no lamp: a real light costs a weak phone too much), dark at the door, warm at the back.
const DARK := Color(0.09, 0.05, 0.13)
const WARM := Color(0.62, 0.15, 0.09)
const GLOW := Color(1.0, 0.56, 0.2)
const RED := Color(0.42, 0.04, 0.07)
const GOLD := Color(0.95, 0.66, 0.24)
const WAX := Color(0.93, 0.84, 0.66)
const FLAME := Color(1.0, 0.88, 0.45)

func _initialize() -> void:
	var walls := ArrayMesh.new()
	_add(walls, _stone(), "stone_dark")
	_add(walls, _arch_band(), "stone_trim")
	_add(walls, _room(), "crypt_room")
	var bad := ResourceSaver.save(walls, OUT + "crypt_walls.res")
	for side: float in [1.0, -1.0]:
		var iron := ArrayMesh.new()
		_add(iron, _iron(side), "iron")
		bad += ResourceSaver.save(iron, OUT + ("crypt_iron_l.res" if side > 0.0 else "crypt_iron_r.res"))
	print("make_crypt_door: %s" % ("saved" if bad == OK else "FAILED"))
	quit(bad)

func _add(mesh: ArrayMesh, st: SurfaceTool, material: String) -> void:
	st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, load(MAT + material + ".tres"))

## The doorway's outline `t` metres outside its edge, left foot → point → right foot.
func _arch(t: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-HALF - t, 0.0)])
	var r := 2.0 * HALF + t
	for i in 9:
		var a := lerpf(PI, acos(-HALF / r), i / 8.0)
		out.append(Vector2(HALF + r * cos(a), SPRING + r * sin(a)))
	for i in range(8, 0, -1):
		out.append(Vector2(-out[i].x, out[i].y))
	out.append(Vector2(HALF + t, 0.0))
	return out

func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## Four corners, clockwise as seen from the side they face.
func _quad(st: SurfaceTool, p: Array[Vector3], c: Array[Color] = []) -> void:
	var n := (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		if not c.is_empty():
			st.set_color(c[i % c.size()])
		st.add_vertex(p[i])

## A flat shape facing the street (+z).
func _flat(st: SurfaceTool, outline: PackedVector2Array, z: float, c := Color.WHITE) -> void:
	var tri := Geometry2D.triangulate_polygon(outline)
	if (outline[tri[1]] - outline[tri[0]]).cross(outline[tri[2]] - outline[tri[0]]) > 0.0:
		tri.reverse()   # the engine draws clockwise corners
	for i in tri:
		st.set_normal(Vector3.BACK)
		st.set_color(c)
		st.add_vertex(Vector3(outline[i].x, outline[i].y, z))

func _stone() -> SurfaceTool:
	var st := _begin()
	var front := PackedVector2Array([Vector2(-SIDE, 0.0), Vector2(-SIDE, TOP), Vector2(SIDE, TOP), Vector2(SIDE, 0.0)])
	var hole := _arch(0.0)
	hole.reverse()
	front.append_array(hole)
	_flat(st, front, FRONT)
	var a := Vector3(-SIDE, 0.0, -FRONT)
	var b := Vector3(SIDE, 0.0, FRONT)
	var up := Vector3(0.0, TOP, 0.0)
	_quad(st, [Vector3(a.x, 0, a.z), Vector3(a.x, 0, a.z) + up, Vector3(a.x, 0, b.z) + up, Vector3(a.x, 0, b.z)])
	_quad(st, [Vector3(b.x, 0, b.z), Vector3(b.x, 0, b.z) + up, Vector3(b.x, 0, a.z) + up, Vector3(b.x, 0, a.z)])
	_quad(st, [Vector3(b.x, 0, a.z), Vector3(b.x, 0, a.z) + up, Vector3(a.x, 0, a.z) + up, Vector3(a.x, 0, a.z)])
	return st

func _arch_band() -> SurfaceTool:
	var st := _begin()
	var inner := _arch(0.0)
	var outer := _arch(BAND)
	var z := FRONT + 0.12
	for i in inner.size() - 1:
		var i0 := Vector3(inner[i].x, inner[i].y, z)
		var i1 := Vector3(inner[i + 1].x, inner[i + 1].y, z)
		var o0 := Vector3(outer[i].x, outer[i].y, z)
		var o1 := Vector3(outer[i + 1].x, outer[i + 1].y, z)
		var back := Vector3(0.0, 0.0, -0.2)
		_quad(st, [i0, o0, o1, i1])
		_quad(st, [o0, o0 + back, o1 + back, o1])
		_quad(st, [i1, i1 + back, i0 + back, i0])
	return st

func _room() -> SurfaceTool:
	var st := _begin()
	var edge := _arch(0.0)
	# Its vault, one brush step of light after the other.
	var steps := [FRONT - 0.02, 0.85, 0.4, 0.0, ROOM_END]
	for s in steps.size() - 1:
		var c := DARK.lerp(WARM, float(s) / (steps.size() - 2))
		for i in edge.size() - 1:
			var p := Vector3(edge[i].x, edge[i].y, steps[s])
			var q := Vector3(edge[i + 1].x, edge[i + 1].y, steps[s])
			var back := Vector3(0.0, 0.0, steps[s + 1] - steps[s])
			_quad(st, [q, q + back, p + back, p], [c])
	# The back wall: rings of light round the coffin.
	for k in 4:
		var ring := PackedVector2Array()
		for p in edge:
			ring.append(Vector2(0.0, 1.0) + (p - Vector2(0.0, 1.0)) * (1.0 - 0.2 * k))
		_flat(st, ring, ROOM_END + 0.01 * k, WARM.lerp(GLOW, k / 3.0))
	# A red carpet with golden edges.
	var y := 0.05
	for strip: Array in [[-HALF, HALF, DARK.lerp(WARM, 0.35), 0.0], [-0.5, 0.5, GOLD, 0.005], [-0.44, 0.44, RED, 0.01]]:
		_quad(st, [Vector3(strip[0], y + strip[3], FRONT), Vector3(strip[0], y + strip[3], ROOM_END), Vector3(strip[1], y + strip[3], ROOM_END), Vector3(strip[1], y + strip[3], FRONT)], [strip[2]])
	# His coffin, standing.
	for k in 3:
		var w := 1.0 - 0.1 * k
		var coffin := PackedVector2Array([Vector2(-0.2, 0.05), Vector2(-0.36, 1.35), Vector2(-0.2, 1.75), Vector2(0.2, 1.75), Vector2(0.36, 1.35), Vector2(0.2, 0.05)])
		for i in coffin.size():
			coffin[i] = Vector2(0.0, 0.9) + (coffin[i] - Vector2(0.0, 0.9)) * Vector2(w - 0.06 * k, w)
		_flat(st, coffin, ROOM_END + 0.12 + 0.01 * k, [Color(0.05, 0.02, 0.05), GOLD, Color(0.2, 0.05, 0.1)][k])
	# Candles: two inside, two at the door.
	for at: Vector3 in [Vector3(0.52, 0.05, -0.2), Vector3(-0.52, 0.05, -0.2), Vector3(1.2, 1.25, FRONT + 0.14), Vector3(-1.2, 1.25, FRONT + 0.14)]:
		_box(st, at + Vector3(0.0, 0.17, 0.0), Vector3(0.1, 0.34, 0.1), WAX)
		_box(st, at + Vector3(0.0, -0.03, 0.0), Vector3(0.24, 0.06, 0.24), GOLD)
		for k in 2:
			var f := 1.0 - 0.45 * k
			var c := at + Vector3(0.0, 0.46, 0.06 + 0.01 * k)
			_flat(st, PackedVector2Array([Vector2(c.x, c.y + 0.2 * f), Vector2(c.x + 0.07 * f, c.y), Vector2(c.x, c.y - 0.1 * f), Vector2(c.x - 0.07 * f, c.y)]), c.z, [GLOW, FLAME][k])
	return st

func _box(st: SurfaceTool, at: Vector3, size: Vector3, c: Color) -> void:
	var h := size * 0.5
	for f: Array in [[Vector3.BACK, Vector3.RIGHT, 1.0], [Vector3.RIGHT, Vector3.FORWARD, 0.75], [Vector3.LEFT, Vector3.BACK, 0.75], [Vector3.UP, Vector3.RIGHT, 1.1]]:
		var n: Vector3 = f[0]
		var r: Vector3 = f[1]
		var u := n.cross(r)
		var o := at + n * h
		var x := r * h
		var y := u * h
		_quad(st, [o - x - y, o - x + y, o + x + y, o + x - y], [Color(c * f[2], 1.0)])

## Two straps, studs and a ring, on the front of a leaf whose hinge is at x 0. `side` 1 = left leaf (reaches to +x), -1 = right.
func _iron(side: float) -> SurfaceTool:
	var st := _begin()
	for y: float in [0.45, 1.6]:
		_box(st, Vector3(side * 0.33, y, 0.055), Vector3(0.62, 0.11, 0.03), Color.WHITE)
		for x: float in [0.12, 0.34, 0.56]:
			_box(st, Vector3(side * x, y, 0.075), Vector3(0.05, 0.05, 0.03), Color.WHITE)
	_box(st, Vector3(side * 0.58, 1.1, 0.055), Vector3(0.12, 0.2, 0.03), Color.WHITE)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.11
	ring.rings = 12
	ring.ring_segments = 5
	var a := ring.get_mesh_arrays()
	for i: int in a[Mesh.ARRAY_INDEX]:
		var up := Basis(Vector3.RIGHT, PI * 0.5)
		st.set_normal(up * a[Mesh.ARRAY_NORMAL][i])
		st.set_color(Color.WHITE)
		st.add_vertex(Vector3(side * 0.58, 1.03, 0.09) + up * a[Mesh.ARRAY_VERTEX][i])
	return st
