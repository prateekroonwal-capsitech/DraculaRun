extends Node

## Frame-time capture for every level through the real game (needs a display for GPU time).
## Per level, 3 s each: idle; sun sweep (target moved every frame like a thumb on the dial);
## drag (the feature's drag hooks, circling the play view).
## Prints avg / p95 / max frame ms, CPU and GPU render ms, draw calls, frames over 8 ms (with
## pipeline compiles on that frame) and how long each drag call took.
##   godot --path . --resolution 540x1170 --disable-vsync --max-fps 0 res://game/scenes/test/FrameStats.tscn [-- --shots=DIR]
## Test harness only: it may use ServiceRegistry.


func _ready() -> void:
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "FrameStatsDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

var _shots := ""
## Levels to measure (1-based); empty = all. On a phone (no command line) edit this to iterate fast.
const ONLY_LEVELS: Array[int] = []
## Instead of idle / sweep / drag: one sunlight death, then (level reloaded) one "caught" death.
const DEATHS := false

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	var vp := get_viewport().get_viewport_rid()
	# Uncapped, also on a phone (no command line there): vsync hides the headroom.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	var prev := 0
	for i in catalog.get_level_count():
		if not ONLY_LEVELS.is_empty() and not ONLY_LEVELS.has(i + 1):
			continue
		get_tree().paused = false
		while scene._loading:   # a slow device may still be fading the last level in
			await get_tree().process_frame
		scene.go_to(catalog.get_entry(i).scene_path)
		var f := await _wait_feature(prev)
		if f == null:
			print("level %d did not start" % (i + 1))
			continue
		prev = f.get_instance_id()
		if _shots != "":   # -- --shots=DIR: intro start (crypt), mid-intro, gameplay view
			await _shot("L%02d_a_crypt" % (i + 1))
			for k in 150:   # mid-glide along the camera path
				await get_tree().process_frame
			await _shot("L%02d_b_intro" % (i + 1))
			while f.run_camera.is_intro_playing():
				await get_tree().process_frame
			for k in 30:
				await get_tree().process_frame
			await _shot("L%02d_c_play" % (i + 1))
		if DEATHS:
			for cause in ["burn", "caught"]:
				if cause == "caught":
					get_tree().paused = false
					while scene._loading:
						await get_tree().process_frame
					scene.go_to(catalog.get_entry(i).scene_path)
					f = await _wait_feature(prev)
					if f == null:
						break
					prev = f.get_instance_id()
				while not f.is_running():   # the intro flight: the run starts after it
					await get_tree().process_frame
				for k in 30:
					await get_tree().process_frame
				await _phase("L%d %s death" % [i + 1, cause], vp, f, cause)
			continue
		for k in 60:
			await get_tree().process_frame
		await _phase("L%d idle " % (i + 1), vp, null)
		await _phase("L%d sweep" % (i + 1), vp, f)
		await _phase("L%d drag " % (i + 1), vp, f, "drag")
	get_tree().quit(0)

var _last_comp := 0

func _phase(label: String, vp: RID, f: ShadowRunFeature, input := "") -> void:
	var ms := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var last := Time.get_ticks_usec()
	var rig: SunRig = f.sun_rig if f and input == "" else null
	if input == "burn":
		f.force_death()
	elif input == "caught":
		f._on_caught(null)
	var size := get_viewport().get_visible_rect().size
	var centre := Vector2(size.x * 0.5, size.y * 0.45)
	var started := Time.get_ticks_msec()
	var slow := PackedStringArray()
	var slow_ms := 25.0 if OS.has_feature("mobile") else 8.0   # phones keep vsync on: 8 ms lists every frame
	var call_ms := PackedStringArray()
	var k := 0
	if input == "drag":
		var t0 := Time.get_ticks_usec()
		f.begin_drag_at(centre)
		call_ms.append("begin %.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	while Time.get_ticks_msec() - started < 3000:
		k += 1
		var secs := (Time.get_ticks_msec() - started) / 1000.0
		if input == "drag":
			var td := Time.get_ticks_usec()
			f.drag_to(centre + Vector2(cos(secs * 2.0), sin(secs * 2.0)) * size.x * 0.3)
			var dd := (Time.get_ticks_usec() - td) / 1000.0
			if dd > 3.0:
				call_ms.append("drag_to@%d %.1f" % [k, dd])
		if rig:
			var t := secs * TAU * 0.5
			rig.set_target(lerpf(rig.azimuth_min, rig.azimuth_max, 0.5 + 0.5 * sin(t)), lerpf(rig.elevation_min, rig.elevation_max, 0.5 + 0.5 * cos(t)))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		var comp := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))
		if ms[-1] > slow_ms:
			slow.append("%.0f@%d(+%d compiles)" % [ms[-1], k, comp - _last_comp])
		_last_comp = comp
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	if input == "drag":
		f.end_drag_at(centre)
	var frames := ms.size()
	var sorted := ms.duplicate()
	sorted.sort()
	var avg := 0.0
	for v in ms:
		avg += v / ms.size()
	print("%s frame avg=%.2f p95=%.2f max=%.2f | render cpu=%.2f gpu=%.2f | draws=%d | phys=%.2fms" % [
		label, avg, sorted[int(sorted.size() * 0.95)], sorted[-1], cpu / frames, gpu / frames, int(draws / frames),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	if not call_ms.is_empty():
		print("    call ms: %s" % ", ".join(call_ms.slice(0, 40)))
	if not slow.is_empty():
		print("    %d frames over %d ms: %s" % [slow.size(), slow_ms, ", ".join(slow.slice(0, 25))])

func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)

func _motion(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)

func _wait_feature(previous_id: int) -> ShadowRunFeature:
	var until := Time.get_ticks_msec() + 30000   # time-based: frames are uncapped here
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs is ShadowLevel:
			var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
			if f and f.is_story_card_open():   # first run on a fresh install: the act card pauses the game
				f.close_story_card()
			if f and f.get_instance_id() != previous_id and (f.is_running() or (f.run_camera and f.run_camera.is_intro_playing())):
				return f
	return null
