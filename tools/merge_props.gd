extends SceneTree
## Offline build step (phones): writes a merged copy of each prop scene to props/merged/, where all
## its MeshInstance3D parts become ONE mesh with one surface per material (a cottage goes from
## 19-34 draw calls to ~4-6). Collision, lights, scripts and every other node are kept; the old
## mesh nodes are removed (or emptied when they have children). Originals are untouched; tools/make_level.py uses the copies.
## Re-run after editing a prop:
##   godot --headless --path . --script res://tools/merge_props.gd
const SR := "res://game/scenes/gameplay/shadow_run/props/"
const OUT := SR + "merged/"
const PROPS := ["village/cottage_small", "village/cottage_large", "village/fence_section", "village/stone_well",
	"village/lamp_post", "casters/building_facade_short", "casters/building_facade_short_b", "casters/building_facade_short_c", "casters/building_facade", "casters/chapel_block",
	"casters/watch_tower", "casters/gatehouse", "casters/stone_arch", "casters/arcade_vault",
	"casters/statue", "casters/pillar", "casters/tree", "casters/covered_wagon"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var failed := 0
	for p: String in PROPS:
		var root := (load(SR + p + ".tscn") as PackedScene).instantiate() as Node3D
		get_root().add_child(root)
		var groups := {}        # material -> SurfaceTool
		# Parts that cast in the source scene, as ONE material-less surface: the shadow pass then
		# draws one surface per prop with the shared shadow pipeline, and trim stops casting.
		var shadow := SurfaceTool.new()
		shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
		var casters := 0
		var parts := 0
		var inv := root.global_transform.affine_inverse()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.owner != root:
				continue
			var xf := inv * mi.global_transform
			for s in mi.mesh.get_surface_count():
				var mat: Material = mi.material_override
				if mat == null: mat = mi.get_surface_override_material(s)
				if mat == null: mat = mi.mesh.surface_get_material(s)
				if not groups.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					groups[mat] = st
				var part: Mesh = mi.mesh
				var from := s
				if mat is ShaderMaterial and (mat as ShaderMaterial).get_shader_parameter("kind") == 5:   # a window
					part = _tagged(mi.mesh, s, parts)
					from = 0
				(groups[mat] as SurfaceTool).append_from(part, from, xf)
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					shadow.append_from(mi.mesh, s, xf)
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casters += 1
			mi.mesh = null
			mi.material_override = null
			parts += 1
			if mi.get_child_count() == 0:
				mi.get_parent().remove_child(mi)   # gone, so the camera's see-through fade finds MergedMesh
				mi.queue_free()
		var merged := ArrayMesh.new()
		for mat in groups:
			var st: SurfaceTool = groups[mat]
			st.commit(merged)
			merged.surface_set_material(merged.get_surface_count() - 1, mat)
		var name: String = p.get_file()
		var mesh_path := OUT + name + "_mesh.res"
		ResourceSaver.save(merged, mesh_path)
		var holder := MeshInstance3D.new()
		holder.name = "MergedMesh"
		holder.mesh = load(mesh_path)
		root.add_child(holder)
		holder.owner = root
		if casters < parts:   # some parts were cast_shadow off: the visible mesh casts nothing
			holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if casters > 0:
				var shadow_path := OUT + name + "_shadow.res"
				ResourceSaver.save(shadow.commit(), shadow_path)
				var sh := MeshInstance3D.new()
				sh.name = "ShadowMesh"
				sh.mesh = load(shadow_path)
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				root.add_child(sh)
				sh.owner = root
		var packed := PackedScene.new()
		var err := packed.pack(root)
		if err == OK:
			err = ResourceSaver.save(packed, OUT + name + ".tscn")
		print("%-32s %2d mesh parts (%d cast) -> %d surfaces  %s" % [p, parts, casters, merged.get_surface_count(), "ok" if err == OK else "ERROR %d" % err])
		if err != OK: failed += 1
		root.free()
	quit(1 if failed else 0)

## The part with its own number (0..1) in the vertex colour's red: painted_surface lights whole windows by it.
func _tagged(mesh: Mesh, surface: int, part: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(surface)
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(Color(fposmod(part * 0.618, 1.0), 0.0, 0.0))
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
