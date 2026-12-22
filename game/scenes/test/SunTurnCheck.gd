extends Node

## Sun-turn counting (headless): a turn counts each time the sun's target comes to rest
## (held still for turn_rest_time, or let go) more than turn_min_degrees from the last
## counted rest. Cases: one hold through two rests = 2; scrub away and back = 0;
## two separate drags = 2; three 3° nudges (separate drags) = 1.
##   godot --headless --path . res://game/scenes/test/SunTurnCheck.tscn

var _failures: int = 0

func _ready() -> void:
	if not has_meta("is_driver"):   # the level replaces this scene: run from a copy under the root
		var driver := Node.new()
		driver.name = "SunTurnDriver"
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
		print("SunTurnCheck: FAIL (level never started)")
		get_tree().quit(1)
		return
	f.sensor.set_active(false)   # turning the sun may light him: this check is only about counting
	for v in f.villagers():
		v.set_active(false)
	var rig := f.sun_rig
	var a0 := rig.target_azimuth
	var e0 := rig.target_elevation

	var t := f.sun_turns()
	f._on_sun_drag_started()
	rig.set_target(a0 + 10.0, e0)
	await _wait(0.5)
	rig.set_target(a0 + 20.0, e0)
	await _wait(0.5)
	f._on_sun_drag_ended()
	_expect("one hold through two rests", f.sun_turns() - t, 2)

	t = f.sun_turns()
	f._on_sun_drag_started()
	rig.set_target(a0 + 35.0, e0)
	await _wait(0.1)   # passes through, never rests
	rig.set_target(a0 + 20.0, e0)
	f._on_sun_drag_ended()
	_expect("scrub away and back", f.sun_turns() - t, 0)

	t = f.sun_turns()
	for to in [a0 + 10.0, a0]:
		f._on_sun_drag_started()
		rig.set_target(to, e0)
		await _wait(0.05)
		f._on_sun_drag_ended()
	_expect("two separate drags", f.sun_turns() - t, 2)

	t = f.sun_turns()
	for k in 3:
		f._on_sun_drag_started()
		rig.set_target(a0 + 3.0 * (k + 1), e0)
		await _wait(0.05)
		f._on_sun_drag_ended()
	_expect("three 3-degree nudges add up", f.sun_turns() - t, 1)

	print("SunTurnCheck: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _expect(what: String, got: int, want: int) -> void:
	print("  %s: %d turn(s) (want %d)" % [what, got, want])
	if got != want:
		_failures += 1
