extends Node

## Building fade variants (headless, Level 10): after load every occluding building draws with
## the solid shaders (no discard); while one fades it wears the *_fade twins on every
## building-shader surface; fading back restores exactly its own materials.
##   godot --headless --path . res://game/scenes/test/BuildingFadeCheck.tscn

var _failures: int = 0

func _ready() -> void:
	if not has_meta("is_driver"):   # the level replaces this scene: run from a copy under the root
		var driver := Node.new()
		driver.name = "BuildingFadeDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	(registry.get_service(&"scene") as SceneManager).go_to("res://game/scenes/gameplay/shadow_run/levels/Level10.tscn")
	var f: ShadowRunFeature = null
	for _i in 2400:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		f = cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel else null
		if f and f.is_story_card_open():
			f.close_story_card()
		if f and f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f and f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING:
			break
	if f == null or not f.is_running():
		print("BuildingFadeCheck: FAIL (level never started)")
		get_tree().quit(1)
		return
	var cam := f.run_camera
	for _k in 10:
		await get_tree().process_frame
	var n := cam._occluders.size()
	var fade_surfaces := 0
	var solid_ok := true
	for i in n:
		var mi := cam._occluders[i] as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var sm := mi.get_active_material(s) as ShaderMaterial
			if sm and sm.shader and sm.shader.resource_path.ends_with("_fade.gdshader") and cam._occluder_fade[i] <= 0.01:
				solid_ok = false
	_check(n > 0, "%d occluding buildings found" % n)
	_check(solid_ok, "every building not fading draws solid")
	var before := {}
	var i0 := -1
	for i in n:   # a building with building-shader surfaces that is not fading now
		var mi := cam._occluders[i] as MeshInstance3D
		if cam._occluder_fade[i] <= 0.01 and cam._fade_twin(mi.get_active_material(0)) != null:
			i0 = i
			break
	_check(i0 >= 0, "a solid building to fade")
	if i0 >= 0:
		var mi := cam._occluders[i0] as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			before[s] = mi.get_active_material(s)
		cam._set_fade_twins(i0, true)
		var all_fade := true
		for s in mi.mesh.get_surface_count():
			var was := before[s] as ShaderMaterial
			if was and cam._fade_twin(was):
				fade_surfaces += 1
				all_fade = all_fade and (mi.get_active_material(s) as ShaderMaterial).shader.resource_path.ends_with("_fade.gdshader")
		_check(all_fade and fade_surfaces > 0, "fading: %d surfaces on the _fade twins" % fade_surfaces)
		cam._set_fade_twins(i0, false)
		var same := true
		for s in mi.mesh.get_surface_count():
			same = same and mi.get_active_material(s) == before[s]
		_check(same, "after the fade its own materials are back")
	print("BuildingFadeCheck: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)

func _check(ok: bool, what: String) -> void:
	print("  %s: %s" % [what, "ok" if ok else "FAILED"])
	if not ok:
		_failures += 1
