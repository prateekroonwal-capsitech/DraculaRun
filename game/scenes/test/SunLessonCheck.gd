extends Node

## Sun lesson (headless, Intro03): the coach's "sun" step ends only when a counted turn puts
## ShadowLevel.sun_lesson_point in shade. A turn that leaves the spot lit keeps the step;
## a real slide on the stick to the right (the shadows follow the thumb) covers it and moves on.
## The arrow stands on the spot, pointing down at it. Hands switched in Settings during the
## lesson: the text names the new side.
##   godot --headless --path . res://game/scenes/test/SunLessonCheck.tscn

var _failures: int = 0

func _ready() -> void:
	if not has_meta("is_driver"):   # the level replaces this scene: run from a copy under the root
		var driver := Node.new()
		driver.name = "SunLessonDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	get_tree().root.size = Vector2i(1080, 2340)   # a phone: on a square screen the spot is under the hint
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	(registry.get_service(&"scene") as SceneManager).go_to("res://game/scenes/gameplay/shadow_run/levels/Intro03.tscn")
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
		print("SunLessonCheck: FAIL (level never started)")
		get_tree().quit(1)
		return
	f.sensor.set_active(false)
	for v in f.villagers():
		v.set_active(false)
	var coach := TutorialCoach.new()   # a fresh coach: the saved "guide done" flag must not matter
	f.add_child(coach)
	coach.setup(f, PackedStringArray(["sun", "goal"]))
	await _wait(0.2)
	_check(coach.current_step() == "sun", "the coach starts on the sun step")
	var save := registry.get_service(&"save") as SaveManager
	var hands: bool = save.get_value(SettingsPanel.SWAP_SIDES_KEY, false)
	for left: bool in [true, false]:
		save.set_value(SettingsPanel.SWAP_SIDES_KEY, left)
		f._apply_control_settings()
		await _wait(0.2)
		_check(("left side" if left else "right side") in f.hud._hint.text, "the text names the %s side" % ("left" if left else "right"))
	save.set_value(SettingsPanel.SWAP_SIDES_KEY, hands)
	f._apply_control_settings()
	var g := f.level.grid
	var spot := g.cell_at(f.level.sun_lesson_point)
	_check(not g.is_shaded(spot), "the lesson spot is lit at the start angle")
	await _turn(f, Vector2(75, 45))   # higher, same direction: the alley still pours light
	_check(not g.is_shaded(spot), "precondition: the wrong turn leaves the spot lit")
	_check(coach.current_step() == "sun", "a turn that leaves the spot lit does not end the step")
	_check(is_zero_approx(coach._arrow.rotation) and absf(coach._arrow.position.x + coach._arrow.pivot_offset.x - f.run_camera.unproject_position(f.level.sun_lesson_point).x) < 5.0,
		"the arrow points down at the spot")
	var js := f.hud.get_joystick()
	f.sun_rig.set_target(75, 40)
	await _wait(0.5)
	js.press_at(js.rest_point())
	for k in 30:
		js.move_to(js.rest_point() + Vector2(225.0 * (k + 1) / 30.0, 0.0))   # 45 degrees
		await get_tree().process_frame
	_check(f.sun_rig.target_azimuth < 35.0, "a slide to the right sends the sun left: the shadows go right")
	js.release()
	await _wait(1.0)
	for _k in 30:
		await _wait(0.1)
		if coach.current_step() != "sun":
			break
	_check(g.is_shaded(spot), "the slide shades the spot")
	_check(coach.current_step() == "goal", "shading the spot ends the sun step (now %s)" % coach.current_step())
	print("SunLessonCheck: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)

func _turn(f: ShadowRunFeature, to: Vector2) -> void:
	f._on_sun_drag_started()
	f.sun_rig.set_target(to.x, to.y)
	await _wait(0.4)
	f._on_sun_drag_ended()
	await _wait(1.0)   # the sun reaches the target and the grid re-casts

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(ok: bool, what: String) -> void:
	print("  %s: %s" % [what, "ok" if ok else "FAILED"])
	if not ok:
		_failures += 1
