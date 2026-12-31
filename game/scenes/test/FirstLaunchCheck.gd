extends SceneTree

## First launch, the way a phone does it: Boot, the loading screen, the terms on it, the map, Play, the act card, then walk with a finger,
## slide the shadows (level 1 teaches it after his first steps) and press Pause. Run it on an EXPORTED build: a script that fails to load there can still work
## from the project folder (2026-12-23: Level 1 had no controls on phones, every check passed).
##   godot --headless --path . --export-pack Android <tmp>/pack.zip     then unzip it to <tmp>/pack
##   godot --headless --path <tmp>/pack -s <repo>/game/scenes/test/FirstLaunchCheck.gd
## Uses the save folder: point APPDATA at an empty folder for a true first launch.

var _bad := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	load("res://game/scripts/utils/RenderScaler.gd").wanted = true   # draws the levels the way a phone does
	create_timer(80.0, true, false, true).timeout.connect(func() -> void:
		_check(false, "finished in 80 s")
		_finish())
	change_scene_to_file("res://game/scenes/boot/Boot.tscn")
	_check(await _until(func() -> bool:
		var scene: Node = root.get_node("ServiceRegistry").get_service(&"scene")
		var loader: Node = scene._loading_screen if scene else null
		return loader != null and loader.visible and loader._fader.modulate.a > 0.9), "the loading screen shows at launch")
	var ui: Node = root.get_node("ServiceRegistry").get_service(&"ui")
	var loader: Node = root.get_node("ServiceRegistry").get_service(&"scene")._loading_screen
	await _until(func() -> bool: return ui.current() != null)
	await create_timer(3.0).timeout
	_check(ui.current() != null and ui.current().name == "TermsPanel" and loader.visible and loader._progress_bar.value < 50.0,
		"the terms come before anything else, on the loading screen, and its bar waits")
	if ui.current():
		await _tap(ui.current().get_node("%AcceptButton"))
	_check(await _until(func() -> bool: return loader._progress_bar.value >= 100.0), "accepted: the bar fills up")
	await _until(func() -> bool: return not loader.visible)   # it swallows taps
	await create_timer(0.6).timeout
	_check(ui.current() == null and not paused, "and the map is his")
	await _tap(current_scene.get_node("%PlayButton"))
	await _until(func() -> bool: return _feature() != null)
	var f := _feature()
	var works := f != null and f.has_method("is_running")
	_check(works, "the level script loaded")
	if not works:
		_finish()
		return
	await _until(func() -> bool: return f.is_story_card_open() or f.is_running())
	if f.is_story_card_open():
		await create_timer(0.5).timeout
		await _tap(ui.current().get_node("%ContinueButton"))
	_check(await _until(func() -> bool: return f.is_running() and not paused), "the level started")
	var help: GDScript = load("res://game/scenes/gameplay/shadow_run/level/LevelHelp.gd")   # found by its path only: must be in the build
	var helpless := []
	var lost := []   # the export once dropped what the levels set inside the shared game scene (2026-12-29: the hills stood at the start)
	for e: Resource in f.catalog.entries:
		var level: Node = (load(e.scene_path) as PackedScene).instantiate()
		if level.get_node("Game/Backdrop").position.z > level.get_node("Goal").position.z or level.get_node("Game/ShadowRunFeature").level != level:
			lost.append(e.id)
		if not level.is_sunrise() and not ResourceLoader.exists(help.path_for(e.scene_path)):   # there the way is one straight road
			helpless.append(e.id)
		level.free()
	_check(helpless.is_empty(), "every level has its help: %s" % [helpless])
	_check(lost.is_empty(), "the hills stand behind the crypt in every level: %s" % [lost])
	var size := root.get_visible_rect().size
	var start: Vector3 = f.dracula.global_position
	await _drag(Vector2(size.x * 0.25, size.y * 0.75), Vector2(0, -160))
	_check(start.distance_to(f.dracula.global_position) > 1.0, "a finger on the left side walks him")
	var sun: float = f.sun_rig.target_azimuth
	await _drag(f.hud.get_joystick().rest_point(), Vector2(-160, 0))
	_check(f.sun_rig.target_azimuth > sun + 20.0, "then a finger on the right side slides the shadows")
	await _tap(f.hud.get_node("%PauseButton"))
	await create_timer(0.3).timeout
	_check(paused and ui.current() != null, "Pause opens the pause panel")
	_finish()

func _feature() -> Node:
	return current_scene.get_node_or_null("Game/ShadowRunFeature") if current_scene else null

func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_bad += 1

func _finish() -> void:
	print("FirstLaunchCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	quit(0 if _bad == 0 else 1)

func _until(cond: Callable) -> bool:
	var end := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < end:
		await process_frame
		if cond.call():
			return true
	return false

func _tap(target: Control) -> void:
	var at := target.get_global_rect().get_center()
	_touch(at, true)
	await create_timer(0.08).timeout
	_touch(at, false)
	await process_frame

## A finger goes down, slides by `by` in 0.6 s, holds as long again and lifts.
func _drag(from: Vector2, by: Vector2) -> void:
	_touch(from, true)
	for i in 40:
		var d := InputEventScreenDrag.new()
		d.position = root.get_final_transform() * (from + by * minf(i / 20.0, 1.0))
		Input.parse_input_event(d)
		await create_timer(0.03).timeout
	_touch(from + by, false)

func _touch(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = down
	t.position = root.get_final_transform() * at
	Input.parse_input_event(t)
