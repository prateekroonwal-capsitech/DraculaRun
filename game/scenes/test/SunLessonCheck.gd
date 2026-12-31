extends Node

## Sun lesson (headless, Intro01 and Intro02): the coach's "sun" step ends only when a counted turn
## puts ShadowLevel.sun_lesson_point in shade. A turn that leaves the spot lit keeps the step;
## a real slide on the stick (the shadows follow the thumb) covers it and moves on.
## The arrow stands on the spot, pointing down at it. Hands switched in Settings during the
## lesson: the text names the new side.
## Something else comes first (walking / going round the patches): until then there is no sun control.
## The turn counter waits for a replay, and the sun can't burn him, not even after the lesson.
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
	await _lesson(registry, "Intro01", Vector2(45, 31), -160.0)
	await _lesson(registry, "Intro02", Vector2(-41, 30), 150.0)
	print("SunLessonCheck: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)

## wrong: a turn that leaves the spot lit. slide: the thumb's way that covers it, px (5 px = 1 degree).
func _lesson(registry: Node, level_name: String, wrong: Vector2, slide: float) -> void:
	print("%s:" % level_name)
	var scene := registry.get_service(&"scene") as SceneManager
	while scene.is_loading():
		await get_tree().process_frame
	scene.go_to("res://game/scenes/gameplay/shadow_run/levels/%s.tscn" % level_name)
	var f: ShadowRunFeature = null
	for _i in 2400:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		f = cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel and cs.name == level_name else null
		if f and f.is_story_card_open():
			f.close_story_card()
		if f and f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f and f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING:
			break
	if f == null or not f.is_running():
		_check(false, "the level starts")
		return
	while scene.is_loading():
		await get_tree().process_frame
	await _wait(0.3)   # a new act's card opens after the loading curtain, and pauses the game
	f.close_story_card()
	f.sensor.set_active(false)
	for v in f.villagers():
		v.set_active(false)
	var coach := TutorialCoach.new()   # a fresh coach: the saved "guide done" flag must not matter
	f.add_child(coach)
	coach.setup(f, f.level.guide)
	await _wait(0.2)
	var js := f.hud.get_joystick()
	await _wait(0.5)   # the stick fades out
	_check(coach.current_step() == f.level.guide[0] and f.level.guide[0] != "sun", "'%s' comes first" % f.level.guide[0])
	_check(f.hud.is_sun_locked() and not js._ring.visible and not f.hud._sun_turns.visible, "no sun control and no turn counter yet")
	f.hud.set_sun_mode(SunInput.Mode.SLIDER)
	_check(not f.hud.get_strip().is_visible_in_tree() and not js._knob.visible, "a slider player sees no sun either")
	f.hud.set_sun_mode(SunInput.Mode.JOYSTICK)
	if f.level.guide[0] == "move":
		_check(coach._finger.position.x + TutorialCoach.FINGER_TIP.x < f.hud.get_play_view_rect().get_center().x, "the glove drags on the left side, as the text says")
		f.dracula.place_at(f.dracula.global_position + Vector3(0, 0, -TutorialCoach.WALK_DONE_M - 0.5), 0.0)
	else:
		f.dracula.place_at(f.level.sun_lesson_point + Vector3(0, 0, TutorialCoach.LESSON_NEAR_M - 0.5), 0.0)
	await _wait(0.6)
	_check(coach.current_step() == "sun", "then the sun step")
	_check(not f.hud.is_sun_locked() and js._ring.visible, "the sun control is there")
	f.hud.set_sun_mode(SunInput.Mode.SLIDER)
	_check(f.hud.get_strip().is_visible_in_tree() and f.hud.get_strip().modulate.a == 1.0 and not js.is_visible_in_tree(), "and the slider for a slider player")
	f.hud.set_sun_mode(SunInput.Mode.JOYSTICK)
	await _wait(0.5)
	_check(not f.hud._sun_turns.visible, "the turn counter is still hidden")
	_check("right side" in f.hud._hint.text, "the text names the right side")
	var g := f.level.grid
	var spot := g.cell_at(f.level.sun_lesson_point)
	_check(not g.is_shaded(spot), "the lesson spot is lit at the start angle")
	await _turn(f, wrong)
	_check(not g.is_shaded(spot), "precondition: the wrong turn leaves the spot lit")
	_check(coach.current_step() == "sun", "a turn that leaves the spot lit does not end the step")
	_check(is_zero_approx(coach._arrow.rotation) and absf(coach._arrow.position.x + coach._arrow.pivot_offset.x - f.run_camera.unproject_position(f.level.sun_lesson_point).x) < 5.0,
		"the arrow points down at the spot")
	f.sun_rig.set_target(f.level.sun_start_azimuth, f.level.sun_start_elevation)
	await _wait(0.5)
	js.press_at(js.rest_point())
	for k in 30:
		js.move_to(js.rest_point() + Vector2(slide * (k + 1) / 30.0, 0.0))
		await get_tree().process_frame
	_check(is_equal_approx(signf(f.level.sun_start_azimuth - f.sun_rig.target_azimuth), signf(slide)), "the sun goes against the thumb: the shadows go with it")
	js.release()
	await _wait(1.0)
	for _k in 30:
		await _wait(0.1)
		if coach.current_step() != "sun":
			break
	_check(g.is_shaded(spot), "the slide shades the spot")
	_check(coach.current_step() == "goal", "shading the spot ends the sun step (now %s)" % coach.current_step())
	_check(f.sun_guard_enabled, "the sun can't burn him after the lesson either")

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
