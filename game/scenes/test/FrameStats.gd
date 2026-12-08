extends Node

## Frame-time capture for every level through the real game (needs a display for GPU time).
## Per level: an idle phase, then a phase that sweeps the sun target every frame like a thumb
## on the dial. Prints avg / p95 / max frame ms, CPU and GPU render ms, draw calls.
##   godot --path . --resolution 540x1170 --disable-vsync --max-fps 0 res://game/scenes/test/FrameStats.tscn
## Test harness only: it may use ServiceRegistry.

const FRAMES := 300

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

func _run() -> void:
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	var prev := 0
	for i in catalog.get_level_count():
		scene.go_to(catalog.get_entry(i).scene_path)
		var f := await _wait_feature(prev)
		if f == null:
			print("level %d did not start" % (i + 1))
			continue
		prev = f.get_instance_id()
		for k in 60:
			await get_tree().process_frame
		await _phase("L%d idle " % (i + 1), vp, null)
		await _phase("L%d sweep" % (i + 1), vp, f)
	get_tree().quit(0)

func _phase(label: String, vp: RID, f: ShadowRunFeature) -> void:
	var ms := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var last := Time.get_ticks_usec()
	var rig: SunRig = f.sun_rig if f else null
	for k in FRAMES:
		if rig:
			var t := k / float(FRAMES) * TAU * 2.0
			rig.set_target(lerpf(rig.azimuth_min, rig.azimuth_max, 0.5 + 0.5 * sin(t)), lerpf(rig.elevation_min, rig.elevation_max, 0.5 + 0.5 * cos(t)))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var sorted := ms.duplicate()
	sorted.sort()
	var avg := 0.0
	for v in ms:
		avg += v / ms.size()
	print("%s frame avg=%.2f p95=%.2f max=%.2f | render cpu=%.2f gpu=%.2f | draws=%d | phys=%.2fms" % [
		label, avg, sorted[int(sorted.size() * 0.95)], sorted[-1], cpu / FRAMES, gpu / FRAMES, int(draws / FRAMES),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])

func _wait_feature(previous_id: int) -> ShadowRunFeature:
	var until := Time.get_ticks_msec() + 30000   # time-based: frames are uncapped here
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs is ShadowLevel:
			var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
			if f and f.get_instance_id() != previous_id and f.is_running():
				return f
	return null
