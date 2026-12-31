extends Node

## Move stick and level map check (2026-12-09), through the real game:
##   1. Home map: scrolled to the bottom, level 1's door sits above the bottom sheet.
##   2. Level 2: pushing the move stick moves Dracula that way, in the shade and in the sun; letting go
##      stops him within about a metre and hides the stick.
##   3. Speed follows the drag; let go of a full run and he slows down instead of stopping dead.
##   4. Two thumbs (real touch events): he walks while the sun turns, and a stray third touch
##      beside the dial does not stop him.
##   godot --path . --resolution 540x960 res://game/scenes/test/MoveStickCheck.tscn [-- --shots=<dir>]
## Test harness only: it may use ServiceRegistry.

var _bad := 0
var _shots := ""

func _ready() -> void:
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "MoveStickCheckDriver"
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
	# 1. Home map
	(registry.get_service(&"save") as SaveManager).set_value(TermsPanel.ACCEPTED_KEY, true)   # else they would pause the map
	scene.go_to("res://game/scenes/Home/Home.tscn")
	var home := await _wait_for(func() -> bool: return get_tree().current_scene is HomeScene) as HomeScene
	if home == null:
		_fail("Home did not open")
	else:
		await _frames(20)
		home._globe.scroll = home._globe._min_scroll()   # spun right back to the start
		await _frames(5)
		var door: Control = home._globe.door(0)
		var sheet_top := home._sheet.get_global_rect().position.y
		var door_bottom := door.get_global_rect().end.y + 50.0   # the number under the door
		print("  map: level 1 door bottom %.0f, sheet top %.0f" % [door_bottom, sheet_top])
		# The globe lays out from drawn sizes: headless (nothing drawn) places the gates wrong,
		# so this only counts in a window (540x960 and 540x1170 both clear the sheet).
		if door_bottom > sheet_top and DisplayServer.get_name() != "headless":
			_fail("level 1 is still under the bottom sheet")
		await _shot("map_bottom")
	# 2. Move stick on level 2
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	await _wait_for(func() -> bool: return not scene.is_loading())   # go_to is refused mid-transition
	scene.go_to(catalog.get_entry(1).scene_path)
	await _wait_for(func() -> bool:
		var cs := get_tree().current_scene
		var ff := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel else null
		return ff != null and (ff.is_running() or (ff.run_camera and ff.run_camera.is_intro_playing())))
	var feature := get_tree().current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if get_tree().current_scene is ShadowLevel else null
	if feature == null:
		_fail("level 2 did not start")
		_finish()
		return
	if feature.run_camera.is_intro_playing():
		feature.run_camera.skip_intro(true)
	await _wait_for(func() -> bool: return feature.is_running() and feature.state == ShadowRunFeature.LevelState.PLAYING)
	for v in feature.villagers():
		v.set_active(false)
	if not feature.hud.is_sun_locked() or feature.hud._sun_turns.visible:
		_fail("level 2 (before the sun is taught) let the player turn the sun")
	await _frames(30)
	var cam := get_viewport().get_camera_3d()
	feature.sensor.shielded = true   # only his walk counts here; RunOverCheck burns him
	var best := 0.0
	for dir: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		var start := feature.dracula.global_position
		var p0 := _left_thumb()   # the left half moves Dracula (the right half is the sun's)
		feature.begin_drag_at(p0)
		for k in 75:
			feature.drag_to(p0 + dir * 110.0)
			await get_tree().physics_frame
			if k == 40 and best == 0.0:
				await _shot("stick_push")
		var moved := Vector2(feature.dracula.global_position.x - start.x, feature.dracula.global_position.z - start.z)
		var along := moved.dot(dir)
		var at_release := feature.dracula.global_position
		feature.end_drag_at(p0 + dir * 110.0)
		await _frames(50)
		var drift := at_release.distance_to(feature.dracula.global_position)
		print("  stick %s: moved %.2f m that way (%.2f m off), after release %.2f m, still moving %s, stick visible %s" % [
			str(dir), along, absf(moved.cross(dir)), drift, feature.dracula.is_moving(), feature._stick_node.visible])
		best = maxf(best, along)
		if drift > 1.3 or feature.dracula.is_moving():
			_fail("he did not stop after letting go (%.2f m)" % drift)
		if feature._stick_node.visible:
			_fail("the stick stayed on screen after letting go")
		if along < -0.3:
			_fail("he moved against the push %s" % str(dir))
	if best < 1.0:
		_fail("no push moved him 1 m")
	await _check_pause_lift(feature)
	await _check_speeds(feature, cam)
	await _check_keys(feature)
	await _check_two_thumbs(feature, cam, scene, catalog)
	_finish()

## A finger lifted while paused must not count as still down after Resume (the next
## single touch would read as a pinch and cancel the move).
func _check_pause_lift(feature: ShadowRunFeature) -> void:
	var p0 := _left_thumb()
	_touch(5, p0 + Vector2(0, 200), true)
	await _frames(3)
	feature.request_pause()
	await _frames(3)
	_touch(5, p0 + Vector2(0, 200), false)   # lifted under the Pause panel: never reaches the feature
	await _frames(3)
	var ui := feature._ui
	if ui.current() is PausePanel:
		(ui.current() as PausePanel)._on_resume_pressed()
	await _wait_for(func() -> bool: return feature.state == ShadowRunFeature.LevelState.PLAYING, 5000)
	await _frames(10)
	var start := feature.dracula.global_position
	_touch(0, p0, true)
	for k in 40:
		_swipe(0, p0 + Vector2(0, -110))
		await get_tree().physics_frame
	var moved := start.distance_to(feature.dracula.global_position)
	_touch(0, p0 + Vector2(0, -110), false)
	await _frames(50)
	print("  after a finger lifted while paused: one touch moved him %.2f m (tracked touches %d)" % [moved, feature._touches.size()])
	if moved < 0.5:
		_fail("a finger lifted while paused blocked the next move (%.2f m)" % moved)

func _touch(index: int, pos: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = pos
	t.pressed = down
	get_viewport().push_input(t, true)

func _swipe(index: int, pos: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = pos
	get_viewport().push_input(d, true)

func _check_two_thumbs(feature: ShadowRunFeature, cam: Camera3D, scene: SceneManager, catalog: LevelCatalog) -> void:
	scene.go_to(catalog.get_entry_by_id("1").scene_path)   # the first level with a free sun
	await _wait_for(func() -> bool:
		var cs := get_tree().current_scene
		var ff := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel else null
		return ff != null and cs.scene_file_path.ends_with("Level01.tscn") and (ff.is_running() or (ff.run_camera and ff.run_camera.is_intro_playing())))
	feature = get_tree().current_scene.get_node("Game/ShadowRunFeature") as ShadowRunFeature
	if feature.hud.is_sun_locked():
		_fail("the sun is locked on a level that is played with it")
	if feature.run_camera.is_intro_playing():
		feature.run_camera.skip_intro(true)
	await _wait_for(func() -> bool: return feature.is_running() and feature.state == ShadowRunFeature.LevelState.PLAYING)
	for v in feature.villagers():
		v.set_active(false)
	await _frames(40)
	var view := get_viewport().get_visible_rect().size
	var knob := Vector2(view.x * 0.75, view.y * 0.7)   # right thumb: the sun stick
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	var far := 0.0
	var turned := 0.0
	var stray_ok := true
	for dir: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		_touch(0, p0, true)
		await _frames(2)
		_swipe(0, p0 + dir * 150.0)
		await _frames(6)
		_touch(1, knob, true)
		var start := feature.dracula.global_position
		var az := feature.sun_rig.azimuth
		for k in 45:
			_swipe(0, p0 + dir * 150.0)
			_swipe(1, knob - Vector2(120.0, 0.0))   # to the left: the sun turns right (the other way burns him here)
			turned = maxf(turned, absf(feature.sun_rig.azimuth - az))
			if k == 20:
				_touch(2, Vector2(view.x * 0.5, view.y * 0.45), true)
			if k == 25:
				stray_ok = stray_ok and feature.is_move_dragging()
				_touch(2, Vector2(view.x * 0.5, view.y * 0.45), false)
			await get_tree().physics_frame
		far = maxf(far, start.distance_to(feature.dracula.global_position))
		if not feature._sun_dragging or not feature.is_move_dragging():
			_fail("one thumb ended the other's control")
		_touch(0, p0, false)
		_touch(1, knob, false)
		await _frames(30)
	print("  two thumbs: walked %.2f m while the sun turned %.1f deg" % [far, turned])
	if far < 1.0 or turned < 1.0:
		_fail("he did not walk while the sun turned")
	if not stray_ok:
		_fail("a stray touch stopped him")

## PC: the movement keys move him like a full push of the stick, with no stick on screen,
## and he stops when they are let go.
func _check_keys(feature: ShadowRunFeature) -> void:
	for action: String in ["move_up", "move_down"]:
		var start := feature.dracula.global_position
		Input.action_press(action)
		for k in 50:
			await get_tree().physics_frame
		var shown := feature._stick_node != null and feature._stick_node.visible
		var moved := feature.dracula.global_position.z - start.z
		Input.action_release(action)
		for k in 60:   # up to 1 s of game time: from a full run he eases to a stop in ~0.55 s
			await get_tree().physics_frame
			if not feature.dracula.is_moving():
				break
		print("  key %s: moved %.2f m along z, still moving %s" % [action, moved, feature.dracula.is_moving()])
		if (moved > -1.0) if action == "move_up" else (moved < 1.0):
			_fail("%s did not move him that way (%.2f m)" % [action, moved])
		if shown:
			_fail("a stick showed while moving with the keys")
		if feature.dracula.is_moving() or feature.is_move_dragging():
			_fail("he did not stop after letting go of %s" % action)

func _check_speeds(feature: ShadowRunFeature, cam: Camera3D) -> void:
	var up := true
	var last_speed := -1.0
	for px: float in [30.0, 50.0, 80.0, 110.0, 135.0, 160.0]:
		var dir := Vector2(0.0, -px if up else px)
		up = not up
		var p0 := _left_thumb()
		feature.begin_drag_at(p0)
		var top := 0.0
		for k in 55:
			feature.drag_to(p0 + dir)
			await get_tree().physics_frame
			top = maxf(top, feature.dracula._cur_speed)
		var v0 := feature.dracula._cur_speed
		var at_release := feature.dracula.global_position
		var was_safe := feature.level.grid.is_walkable(feature.level.grid.cell_at(at_release))
		feature.end_drag_at(p0 + dir)
		var t0 := Time.get_ticks_msec()
		while feature.dracula.is_moving() and Time.get_ticks_msec() - t0 < 2000:
			await get_tree().physics_frame
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		print("  drag %3d px: top %.2f m/s; let go at %.2f m/s, stops in %.2f s / %.2f m" % [
			px, top, v0, took, at_release.distance_to(feature.dracula.global_position)])
		if top < last_speed - 0.05:
			_fail("a longer drag was slower")
		last_speed = top
		if was_safe and not feature.level.grid.is_walkable(feature.level.grid.cell_at(feature.dracula.global_position)):
			_fail("let go in the shade, he slid into the sun")
		if v0 > 5.0 and (took < 0.3 or took > 1.0):
			_fail("a released run should slow down over 0.3-1 s")
		await _frames(20)

func _finish() -> void:
	print("MoveStickCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

func _fail(msg: String) -> void:
	_bad += 1
	print("  FAIL: " + msg)

func _left_thumb() -> Vector2:
	var view := get_viewport().get_visible_rect().size
	return Vector2(view.x * 0.25, view.y * 0.7)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wait_for(cond: Callable, timeout_ms: int = 30000) -> Variant:
	var until := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if cond.call():
			return get_tree().current_scene if get_tree().current_scene is HomeScene else true
	return null

func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))
