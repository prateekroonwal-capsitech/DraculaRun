extends SceneTree
## The testers' cheat menu in the real game: its button on the map and in a level, both switches, every button, and nothing of
## it stays in the save but what was won. It ERASES the save it finds, so it stops when there is progress in it: give it a
## folder of its own (APPDATA).
## godot --headless --path . --script res://game/scenes/test/CheatMenuCheck.gd [-- --shots=<dir>]   (exit 0 = pass, about 40 s)

const LEVEL_10 := 9   # Market Square, three keys and two guards

var _bad := 0
var _shots := ""
var _scene: SceneManager
var _save: SaveManager
var _ui: UIManager
var _menu: CanvasLayer
var _catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")

func _initialize() -> void:
	_run.call_deferred()
	create_timer(100.0, true, false, true).timeout.connect(func() -> void:   # a check that hangs has failed
		_check(false, "finished in 100 s")
		_finish())

func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1

func _finish() -> void:
	print("CheatMenuCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout

func _shot(file: String) -> void:
	if _shots != "":
		await _wait(0.6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_shots, file])

## The map once it is there and still, another one than `old`.
func _map(old: Node = null) -> HomeScene:
	while true:
		await process_frame
		var home := current_scene as HomeScene
		if home and home != old and not _scene.is_loading():
			await _wait(0.3)
			return home
	return null

func _playing(old: ShadowRunFeature = null) -> ShadowRunFeature:
	while true:
		await process_frame
		var f := current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if current_scene else null
		if f == null or f == old:
			continue
		if f.is_story_card_open():
			f.close_story_card()
		if f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING and not _scene.is_loading():
			await _wait(0.4)   # an act's card opens after the loading screen
			f.close_story_card()
			await _wait(0.1)
			return f
	return null

## A finger on it.
func _tap(target: Control) -> void:
	for down in [true, false]:
		var t := InputEventScreenTouch.new()
		t.pressed = down
		t.position = root.get_final_transform() * target.get_global_rect().get_center()
		Input.parse_input_event(t)
		await _wait(0.06)

## Opens the menu and presses one of its buttons ("" = none, it stays open).
func _cheat(button: String) -> void:
	await _wait(0.1)
	await _tap(_menu._button)
	await _wait(0.1)
	if button == "":
		return
	var b := _ui.current().get_node("%" + button) as Button
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	await _wait(0.1)
	if _ui.current() and _ui.current().has_node("%DoneButton"):   # a switch leaves it open in a level
		_ui.current().close()
		await _wait(0.1)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
	var services: Node = load("res://game/autoloads/GameService.gd").new()
	services.name = "GameService"
	root.add_child(services)
	var registry := root.get_node("ServiceRegistry")
	_scene = registry.get_service(&"scene")
	_save = registry.get_service(&"save")
	_ui = registry.get_service(&"ui")
	if LevelProgress.completed_count(_save, _catalog) > 0:
		_check(false, "there is progress in this save, it would be erased: use another APPDATA")
		_finish()
		return
	var twin: CanvasLayer = load("res://game/scenes/test/CheatMenu.tscn").instantiate()
	var ticked: bool = twin.enabled
	twin.enabled = false
	root.add_child(twin)
	await _wait(0.1)
	_check(not is_instance_valid(twin), "without its tick there is no button")
	_menu = services.get_node_or_null("CheatMenu")
	_check((_menu != null) == ticked, "ticked: %s, and so it is in the game" % ticked)
	if _menu == null:
		_finish()
		return
	_save.set_value(TermsPanel.ACCEPTED_KEY, true)
	_scene.go_to("res://game/scenes/Home/Home.tscn")
	var home := await _map()
	_check(_menu._button.visible and _menu._button.text == "Cheats" and not _menu._button.get_global_rect().intersects(home.play_button.get_global_rect()),
		"the button is on the map, clear of Play")
	await _shot("1_map")
	await _cheat("")
	var sheet := _ui.current()
	_check(paused and sheet.get_node("%WinButton").disabled and sheet.get_node("%BurnButton").disabled and not sheet.get_node("%DropsButton").disabled,
		"it opens over a still map; what needs a level is grey")
	await _shot("2_sheet_map")
	sheet.close()
	await _wait(0.1)
	_check(not paused and _ui.current() == null, "Done: the map goes on")

	await _cheat("OpenRow")
	home = await _map(home)
	var doors := range(_catalog.get_level_count())
	_check(doors.all(home._is_unlocked) and _menu._button.text == "Cheats: on", "all %d levels are open, the button says so" % doors.size())
	_check(not doors.slice(1).any(func(i: int) -> bool: return LevelProgress.is_unlocked(_save, _catalog, i)) and int(_save.get_value(HomeScene.GATES_SEEN_KEY, 0)) == 0,
		"the save knows nothing of it")
	await _shot("3_map_open")
	await _cheat("DropsButton")
	home = await _map(home)
	_check(Wardrobe.purse(_save) == 10 and home.get_node("%PurseDrops").text == "10", "10 more drops")

	home._on_door_pressed(LEVEL_10)
	home._on_play_pressed()
	var f := await _playing()
	_check(f.level.level_title == "Market Square" and _menu._button.visible, "level 10 can be played, the button is there")
	await _shot("4_level")
	var stood := f.dracula.global_position
	await _cheat("")
	_check(paused and _ui.current() != null and f.dracula.global_position.is_equal_approx(stood), "a finger on it opens it, he stays where he is")
	await _shot("5_sheet_level")
	_ui.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.1)
	_check(not paused and _ui.current() == null and f.state == ShadowRunFeature.LevelState.PLAYING, "the phone's back key closes it")
	await _cheat("SafeRow")
	var grid := f.level.grid
	var sun := Vector3.INF
	for i in grid.cell_count():   # a place in the sun
		@warning_ignore("integer_division")
		var c := Vector2i(i % grid.cols, i / grid.cols)
		if not grid.is_solid(c) and not grid.is_shaded(c):
			sun = grid.cell_center(c)
			break
	f.dracula.place_at(sun)
	await _wait(2.0)
	_check(f.sensor.exposure == 0.0 and f.state == ShadowRunFeature.LevelState.PLAYING, "two seconds in the sun: nothing burns")
	var guard: VillagerController = f.villagers()[0]
	f.dracula.place_at(guard.global_position + guard.global_basis.z * 2.5)
	await _wait(0.8)
	_check(guard.state == VillagerController.State.PATROL and guard.meter_value == 0.0, "right before a guard: he sees nothing")
	await _cheat("SafeRow")   # off: both places are what they should be
	f.dracula.place_at(guard.global_position + guard.global_basis.z * 2.5)
	await _wait(0.8)
	_check(guard.state != VillagerController.State.PATROL or guard.meter_value > 0.0, "switched off: he sees him")
	f.dracula.place_at(sun)
	await _wait(0.4)
	_check(f.sensor.exposure > 0.0, "switched off: the sun burns")
	await _cheat("SafeRow")
	await _cheat("KeysButton")
	await _wait(1.5)
	_check(f.level.goal.keys_left == 0 and f.hud._keys_count.text == "3/3", "all keys: %s" % f.hud._keys_count.text)
	await _cheat("BurnButton")
	while not _ui.current() is GameOverPanel:
		await process_frame
	_check(true, "he burns")
	(_ui.current() as GameOverPanel).retry_requested.emit()
	f = await _playing(f)
	await _cheat("WinButton")
	while not _ui.current() is LevelCompletePanel:
		await process_frame
	_check(LevelProgress.is_completed(_save, "market_square"), "the level is won, for good")
	(_ui.current() as LevelCompletePanel).home_requested.emit()
	home = await _map()

	home._on_door_pressed(doors.back())
	home._on_play_pressed()
	f = await _playing()
	await _cheat("WinButton")
	while not _ui.current() is LevelCompletePanel:
		await process_frame
	var won := _ui.current() as LevelCompletePanel
	_check(won._next.text == "Finish" and won._retry.visible and not won._home.visible, "the last level: Finish and Retry on the win sheet, no Home")
	await _shot("5_last_win")
	won._retry.pressed.emit()
	f = await _playing(f)
	_check(f.level.is_sunrise(), "Retry plays the last level again")
	await _cheat("WinButton")
	while not _ui.current() is LevelCompletePanel:
		await process_frame
	won = _ui.current() as LevelCompletePanel
	won.next_requested.emit()
	await _wait(0.5)
	_check(f.is_story_card_open(), "Finish shows the ending")
	_ui.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	home = await _map()
	_check(not paused, "the back key there leads to the map")

	await _cheat("OpenRow")
	home = await _map(home)
	_check(not home._is_unlocked(8) and home._is_unlocked(10) and not home._is_unlocked(14), "switched off: level 11 stays open because 10 is won, level 15 is shut")
	await _cheat("")
	sheet = _ui.current()
	var erase := sheet.get_node("%NewButton") as Button
	erase.pressed.emit()
	await _wait(0.2)
	_check(LevelProgress.is_completed(_save, "market_square") and erase.text.begins_with("Sure?"), "New player: the first tap only asks")
	await _shot("6_sure")
	erase.pressed.emit()
	while not _ui.current() is TermsPanel:
		await process_frame
	await _wait(0.5)
	_check(_scene.is_loading() and _scene._loading_screen.visible, "a new player is asked for the terms again, on the loading screen")
	await _shot("7_new_player")
	(_ui.current() as TermsPanel)._accept.pressed.emit()
	home = await _map()
	_save.load_game()   # from the disk
	_check(LevelProgress.completed_count(_save, _catalog) == 0 and Wardrobe.purse(_save) == 0 and not home._is_unlocked(1), "the second one erases everything")
	_finish()
