extends SceneTree
## Offline build step (phones): writes a merged copy of each prop scene to props/merged/, where all its MeshInstance3D
## parts become ONE mesh, drawn in one go (a cottage was 19-34 draws, then 8, one per material): each corner says in its
## vertex colour which part it is, and <name>_paint.tres holds the settings of all parts (painted_surface, `kind` 8).
## A material that cannot join gets a surface of its own. Triangles nobody can see are left out. Collision, lights,
## scripts and every other node are kept; originals are untouched; tools/make_level.py uses the copies.
## Re-run after editing a prop:
##   godot --headless --path . --script res://tools/merge_props.gd
const SR := "res://game/scenes/gameplay/shadow_run/props/"
const OUT := SR + "merged/"
const PROPS := ["village/cottage_small", "village/cottage_large", "village/fence_section", "village/stone_well",
	"village/lamp_post", "casters/building_facade_short", "casters/building_facade_short_b", "casters/building_facade_short_c", "casters/building_facade", "casters/chapel_block",
	"casters/watch_tower", "casters/gatehouse", "casters/stone_arch", "casters/arcade_vault",
	"casters/statue", "casters/pillar", "casters/tree", "casters/covered_wagon",
	"village/hide/barrel_hide", "village/hide/haystack_hide", "village/hide/covered_cart_hide", "village/hide/crate_stack_hide", "sunlock/SunGate",
	"landmarks/crooked_tree", "landmarks/watch_hut", "landmarks/fountain", "landmarks/key_sign", "landmarks/gargoyle",
	"landmarks/chapel_front", "landmarks/garlic_load", "landmarks/gap_barrel", "landmarks/stall_cream", "landmarks/stall_pumpkins", "landmarks/windmill", "landmarks/mill_sails", "landmarks/scarecrow",
	"landmarks/lantern_face", "landmarks/lantern_sign", "landmarks/graves", "landmarks/bell_grave", "landmarks/gnome_bridge", "landmarks/gnome", "landmarks/bell_gate"]
const ONLY_BELOW := {"sunlock/SunGate": "Bars", "landmarks/key_sign": "Key", "landmarks/mill_sails": "Sails", "landmarks/scarecrow": "Body",
	"landmarks/lantern_face": "Lanterns", "landmarks/lantern_sign": "Lanterns", "landmarks/gnome": "Gnome"}   # the rest of the gate changes in play

const PAINT := "res://game/assets/shaders/painted_surface.gdshader"
const POSTER := "res://game/assets/materials/village/wanted_poster.tres"
## What each kind of painted_surface is set up with. A second wood (4) or plain prop (7) goes to the same names + "_b".
const SETTINGS := {
	1: ["pattern", "stone_color", "stone_color_alt", "mortar_color", "block_size"],
	2: ["pattern", "noise_tex", "plaster_color", "patchiness", "plinth_height", "bare_brick", "grime_height", "grime_amount"],
	3: ["roof_pattern", "roof_color", "roof_color_alt", "row_height", "tile_width", "thatch", "house_colors"],
	4: ["noise_tex", "wood_color", "grain_strength"],
	5: ["glass_color", "lit_color", "lit_share", "glow"],
	7: ["noise_tex", "color", "stroke", "contrast", "ink_edge", "cracks"],
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var failed := 0
	for p: String in PROPS:
		if not _merge(p):
			failed += 1
	quit(1 if failed else 0)

func _merge(p: String) -> bool:
	var root := (load(SR + p + ".tscn") as PackedScene).instantiate() as Node3D
	# Barrels are a scene of their own inside the hiding place: make them part of it.
	for n: Node3D in root.find_children("*", "Node3D", true, false):
		if n.scene_file_path.ends_with("/barrel.tscn"):
			for c in n.get_children():
				c.owner = root
			n.scene_file_path = ""
	var below := root.get_node(ONLY_BELOW[p]) as Node3D if ONLY_BELOW.has(p) else root
	var swings: Array = root.get_node("PassBy").get(&"swings") if below == root and root.has_node("PassBy") else []   # what rocks stays a mesh of its own
	var parts: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in below.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.owner == root and _is_shown(mi, root) and mi != root.get(&"entry_marker") and not swings.has(mi.get_parent()):
			parts.append(mi)
	var boxes := []   # [into the box, half its size]: what lies inside is buried
	for mi in parts:
		if mi.mesh is BoxMesh:
			boxes.append([_place(mi, below).affine_inverse(), (mi.mesh as BoxMesh).size * 0.5 - Vector3.ONE * 0.001])
	var surfaces := {}      # what it is drawn with -> SurfaceTool; "together" = the parts that share one draw
	var together := {}      # number in the corners -> its material
	# Parts that cast in the source scene, as ONE material-less surface: the shadow pass then
	# draws one surface per prop with the shared shadow pipeline, and trim stops casting.
	var shadow := SurfaceTool.new()
	shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var casters := 0
	var before := 0
	for i in parts.size():
		var mi := parts[i]
		var xf := _place(mi, below)
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var number := _number(together, mat)
			var key: Variant = "together" if number >= 0 else mat
			if not surfaces.has(key):
				surfaces[key] = SurfaceTool.new()
				(surfaces[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			# red: painted_surface lights whole windows by their own number; green: which part this is
			var tag := Color(fposmod(i * 0.618, 1.0), maxi(number, 0) / 255.0, 0.0)
			before += _add(surfaces[key], mi.mesh, s, xf, tag, boxes)
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow.append_from(mi.mesh, s, xf)
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casters += 1
	for mi in parts:
		var parent := mi.get_parent()
		mi.mesh = null
		mi.material_override = null
		if mi.get_child_count() == 0:
			parent.remove_child(mi)   # gone, so the camera's see-through fade finds MergedMesh
			mi.free()
		if parent != root and parent != below and parent.get_child_count() == 0:
			parent.free()   # an emptied barrel
	var name := p.get_file()
	var merged := ArrayMesh.new()
	for key: Variant in surfaces:
		(surfaces[key] as SurfaceTool).commit(merged)
		var mat: Material = _paint(together, name) if key is String else key
		merged.surface_set_material(merged.get_surface_count() - 1, mat)
	var holder := MeshInstance3D.new()
	holder.name = "MergedMesh"
	holder.mesh = _saved(merged, name + "_mesh.res")
	below.add_child(holder)
	holder.owner = root
	if casters < parts.size():   # some parts were cast_shadow off: the visible mesh casts nothing
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if casters > 0:
			var sh := MeshInstance3D.new()
			sh.name = "ShadowMesh"
			sh.mesh = _saved(shadow.commit(), name + "_shadow.res")
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			below.add_child(sh)
			sh.owner = root
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT + name + ".tscn")
	var after := 0
	for s in merged.get_surface_count():
		after += merged.surface_get_array_index_len(s) / 3
	print("%-32s %2d mesh parts (%d cast) -> %d draws, %4d -> %4d triangles  %s" % [p, parts.size(), casters, merged.get_surface_count(), before, after, "ok" if err == OK else "ERROR %d" % err])
	root.free()
	return err == OK

## n's place inside `top`. By hand: added to the tree, the prop's script would run and its changes would be saved.
func _place(n: Node3D, top: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != top:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf

func _is_shown(n: Node3D, top: Node3D) -> bool:
	while n != top:
		if not n.visible:
			return false
		n = n.get_parent() as Node3D
	return true

## The number for the corners painted with `mat` in the shared draw, or -1: it needs a draw of its own.
func _number(together: Dictionary, mat: Material) -> int:
	var kind := -1
	if mat and mat.resource_path == POSTER:
		kind = 8
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path == PAINT:
		kind = (mat as ShaderMaterial).get_shader_parameter("kind")
	if kind != 8 and not SETTINGS.has(kind):
		return -1
	for number: int in [kind, kind + 10] if kind in [4, 7] else [kind]:
		if not together.has(number):
			together[number] = mat
		if together[number] == mat:
			return number
	return -1

## One material with the settings of all of them.
func _paint(together: Dictionary, name: String) -> Material:
	if together.size() == 1:
		return together.values()[0]
	var out := ShaderMaterial.new()
	out.shader = load(PAINT)
	out.set_shader_parameter("kind", 8)
	for number: int in together:
		if number == 8:
			out.set_shader_parameter("poster", (together[8] as StandardMaterial3D).albedo_texture)
			continue
		var mat := together[number] as ShaderMaterial
		for setting: String in SETTINGS[number % 10]:
			var value: Variant = mat.get_shader_parameter(setting)
			if value != null:
				out.set_shader_parameter(setting + ("_b" if number > 10 and setting != "noise_tex" else ""), value)
		if number == 1:
			out.set_shader_parameter("stone_grime", Vector2(mat.get_shader_parameter("grime_height"), mat.get_shader_parameter("grime_amount")))
	return _saved(out, name + "_paint.tres")

func _saved(res: Resource, file: String) -> Resource:
	ResourceSaver.save(res, OUT + file)
	return load(OUT + file)

## Adds a surface without the triangles nobody can see: without area (a ball's poles), buried in a box of the same prop,
## or lying face down on the ground. Returns how many there were.
func _add(st: SurfaceTool, mesh: Mesh, surface: int, xf: Transform3D, tag: Color, boxes: Array) -> int:
	var a := mesh.surface_get_arrays(surface)
	var corners: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(corners.size()))
	var at := {}   # corner of the part -> corner of the merged mesh
	var next: int = st.get_meta(&"corners", 0)
	for t in range(0, index.size(), 3):
		var tri := [xf * corners[index[t]], xf * corners[index[t + 1]], xf * corners[index[t + 2]]]
		var down := (xf.basis * normals[index[t]]).normalized().y < -0.9
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length() < 1e-7 or _is_buried(tri, boxes) \
				or (down and maxf(tri[0].y, maxf(tri[1].y, tri[2].y)) < 0.02):
			continue
		for k in 3:
			var c := index[t + k]
			if not at.has(c):
				at[c] = next
				next += 1
				st.set_color(tag)
				st.set_normal((xf.basis * normals[c]).normalized())
				st.set_uv(uvs[c] if uvs else Vector2.ZERO)
				st.add_vertex(tri[k])
			st.add_index(at[c])
	st.set_meta(&"corners", next)
	return index.size() / 3

func _is_buried(tri: Array, boxes: Array) -> bool:
	return boxes.any(func(b: Array) -> bool:
		return tri.all(func(c: Vector3) -> bool:
			var l: Vector3 = (b[0] * c).abs()
			return l.x < b[1].x and l.y < b[1].y and l.z < b[1].z))
