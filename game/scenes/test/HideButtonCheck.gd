extends Node

## Hide button check (2026-12-15), through the real game on Level 7 (it has hiding spots):
##   1. No button far from a spot; "Hide" when Dracula stands 1.2 m from a free one.
##   2. A real tap on the button hides him there, and the sun stick (whose half of the screen
##      the button sits on) never takes the tap.
##   3. The button then says "Leave" and counts the seconds he can stay; a tap brings him out.
##   godot --path . --resolution 540x1170 res://game/scenes/test/HideButtonCheck.tscn [-- --shots=<dir>]
## Test harness only: it may use ServiceRegistry.

var _bad := 0
var _shots := ""

func _ready() -> void:
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "HideButtonCheckDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	await _wait_for(func() -> bool: return not scene.is_loading())
	scene.go_to("res://game/scenes/gameplay/shadow_run/levels/Level07.tscn")
	await _wait_for(func() -> bool:
		var cs := get_tree().current_scene
		var ff := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel else null
		return ff != null and (ff.is_running() or (ff.run_camera and ff.run_camera.is_intro_playing())), 60000)
	var f := get_tree().current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if get_tree().current_scene is ShadowLevel else null
	if f == null:
		_fail("level 7 did not start")
		_finish()
		return
	if f.run_camera.is_intro_playing():
		f.run_camera.skip_intro(true)
	await _wait_for(func() -> bool: return f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING)
	await _wait_for(func() -> bool: return not scene._loading_screen.visible)   # it swallows taps while it fades
	for v in f.villagers():
		v.set_active(false)
	var btn := f.hud.get_hide_button()
	await _frames(10)
	_check(btn.visible == (f.near_hide_spot() != null), "the button shows only near a free spot")
	if f.hide_spots().is_empty():
		_fail("level 7 has no hiding spots")
		_finish()
		return
	var spot: HideSpot = f.hide_spots()[0]
	var e := spot.entry_position()
	f.dracula.place_at(e + Vector3(0.0, 0.0, 1.2), 0.0)
	await _frames(20)
	var label := btn.get_node("HideLabel") as Label
	_check(btn.visible and label.text == "Hide", "Hide shows 1.2 m from a spot")
	await _shot("hide_near")
	var az := f.sun_rig.target_azimuth
	await _tap(btn.get_global_rect().get_center())
	_check(not f.hud.get_joystick().is_dragging() and is_equal_approx(f.sun_rig.target_azimuth, az), "the tap did not grab the sun stick")
	await _wait_for(func() -> bool: return f.hidden_spot() != null, 4000)
	_check(f.hidden_spot() == spot, "tapping Hide hid him in that spot")
	await _frames(10)
	_check(btn.visible and label.text.begins_with("Leave "), "the button says Leave and the seconds while hidden (%s)" % label.text)
	await _shot("hide_in")
	await _tap(btn.get_global_rect().get_center())
	await _frames(10)
	_check(f.hidden_spot() == null, "tapping Leave brought him out")
	var him := f.dracula
	await _wait_for(func() -> bool: return him.body_visual.mesh.visible and him.visual.scale.is_equal_approx(Vector3.ONE) \
		and him.visual.position.length() < 0.01 and absf(him.body_visual.position.y) < 0.01, 1500)
	_check(him.body_visual.mesh.visible and him.visual.scale.is_equal_approx(Vector3.ONE) and him.visual.position.length() < 0.01,
		"and he stands there whole (scale %s, off %s)" % [him.visual.scale, him.visual.position])
	_finish()

func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var t := InputEventScreenTouch.new()
		t.index = 3
		t.position = pos
		t.pressed = down
		get_viewport().push_input(t, true)
		await _frames(2)

func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_bad += 1

func _finish() -> void:
	print("HideButtonCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

func _fail(msg: String) -> void:
	_check(false, msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wait_for(cond: Callable, timeout_ms: int = 30000) -> bool:
	var until := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if cond.call():
			return true
	return false

func _shot(file: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file + ".png"))
