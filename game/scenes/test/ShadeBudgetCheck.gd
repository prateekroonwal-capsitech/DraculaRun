extends Node

## Shade-ray budget (headless): ShadeGrid spends at most frame_budget_ms of ray time per
## rendered frame, however many physics ticks that frame runs. Run at a low frame rate
## (several ticks per frame) with a 1 ms budget while the sun turns; the ray time of every
## frame must stay near the budget, and the shade passes must still finish.
## Also: the quick walking regions round Dracula match the plain flood.
##   godot --headless --path . --max-fps 15 res://game/scenes/test/ShadeBudgetCheck.tscn

var _failures: int = 0

func _ready() -> void:
	if not has_meta("is_driver"):   # the level replaces this scene: run from a copy under the root
		var driver := Node.new()
		driver.name = "ShadeBudgetDriver"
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
	(registry.get_service(&"scene") as SceneManager).go_to(catalog.get_entry_by_id("1").scene_path)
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
		print("ShadeBudgetCheck: FAIL (level never started)")
		get_tree().quit(1)
		return
	f.sensor.set_active(false)
	var g := f.level.grid
	g.frame_budget_ms = 1.0
	g._movers.clear()   # villager shadows re-cast whole (not sliced): this checks the sliced sun pass
	var v0 := g.shade_version
	var worst := 0
	var frames := 0
	var a0 := f.sun_rig.target_azimuth
	for k in 45:   # 3 s at 15 fps: the sun moves every frame, like a thumb on the stick
		f.sun_rig.set_target(a0 - 20.0 * sin(k * 0.15), f.sun_rig.target_elevation)
		g.request_refresh()
		await get_tree().process_frame
		if g._frame == Engine.get_process_frames() - 1 or g._frame == Engine.get_process_frames():
			worst = maxi(worst, g._frame_used_usec)
		frames += 1
	g.refresh_soon()
	for k in 120:
		await get_tree().process_frame
		worst = maxi(worst, g._frame_used_usec)
	var passes := g.shade_version - v0
	# The quick labels round Dracula, taken over the whole grid, must match the plain cell-by-cell flood.
	var same := g.walk_labels_near(Vector2i.ZERO, g.cols + g.rows) == g.walk_labels()
	# One 16-ray chunk may run past the budget before the check sees it.
	var ok := worst <= 1000 + 400 and passes >= 1 and same
	print("  ray time: worst frame %.2f ms (budget 1.00), %d shade passes finished, %d ticks/frame" % [
		worst / 1000.0, passes, Engine.physics_ticks_per_second / maxi(1, Engine.max_fps)])
	print("  walking regions: %s" % ("same as the plain flood" if same else "WRONG"))
	print("ShadeBudgetCheck: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
