extends Node

## Play-test of the Night Road UI through the real game: boots GameService, opens the map,
## accepts the terms, taps a locked and an open door, plays Level 1, drives the exposure ring, opens Pause
## (Resume, Restart, Home), Settings and Credits, the back key on the map and in a level, and Game Over. Saves a PNG per step.
## Needs a display (screenshots):
##   godot --path . --resolution 540x1170 res://game/scenes/test/MapPlayTest.tscn -- --out=C:/tmp/play
## Exit code 0 = every check passed. Test harness only: it may use ServiceRegistry.

var _texts := false
var _out := "user://map_play"
var _failures := 0
var _registry: Node
var _scene: SceneManager
var _ui: UIManager
var _bus: Node
var _audio: AudioManager

func _ready() -> void:
	# go_to() frees the current scene, so drive from a root-level node.
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "MapPlayDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _check(ok: bool, msg: String) -> void:
	if _texts and not ok and not "texts.csv" in msg:
		return   # it compares with an English word
	print(("ok:   " if ok else "FAIL: ") + msg)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	if _texts:
		_check_texts(name)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])

## --texts: a made-up language, a third longer than English, in which every text of the table wears ‹ ›. A word without them is not in the table:
## a translation could not reach it. The pictures show whether the longer words fit.
func _mark_texts() -> void:
	_texts = true
	var made_up := Translation.new()
	made_up.locale = "eo"
	var table := FileAccess.open("res://game/assets/texts/texts.csv", FileAccess.READ)
	table.get_csv_line()
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() > 1:
			made_up.add_message(row[0], "‹%s%s›" % [row[1], "en".repeat(ceili(row[1].length() / 6.0))])
	TranslationServer.add_translation(made_up)
	TranslationServer.set_locale("eo")

func _check_texts(screen: String) -> void:
	var word := RegEx.create_from_string("[A-Za-z]{2}")
	var seen := 0
	for c in get_tree().root.find_children("*", "Control", true, false):
		var testers := c.owner != null and c.owner.scene_file_path.begins_with("res://game/scenes/test/")   # the cheat menu is English only
		if (c is Label or c is Button) and c.is_visible_in_tree() and not testers:
			if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
				continue   # the engine's licence stays as it is
			var shown: String = c.atr(c.text)
			if word.search(shown):
				seen += 1
				if not "‹" in shown:
					_check(false, "%s: \"%s\" (%s) is not in texts.csv" % [screen, shown, c.name])
	_check(true, "%s: %d texts, looked up in the table" % [screen, seen])

func _run() -> void:
	if "--texts" in OS.get_cmdline_user_args():
		_mark_texts()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_registry = get_tree().root.get_node_or_null("ServiceRegistry")
	if not _registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	_scene = _registry.get_service(&"scene") as SceneManager
	_ui = _registry.get_service(&"ui") as UIManager
	_bus = _registry.get_service(&"bus")
	_audio = _registry.get_service(&"audio") as AudioManager

	# 1. Map: a new player accepts the terms first; one who had switched the sound off finds both sliders at 0
	var saved := _registry.get_service(&"save") as SaveManager
	var volumes := [saved.get_value(SettingsPanel.MUSIC_KEY, 1.0), saved.get_value(SettingsPanel.SOUNDS_KEY, 1.0)]
	saved.set_value(SettingsPanel.OLD_MUTE_KEY, true)
	saved.delete_value(TermsPanel.ACCEPTED_KEY)
	_scene.go_to("res://game/scenes/Home/Home.tscn")
	for i in 900:
		await get_tree().process_frame
		if _ui.current() is TermsPanel:
			break
	await get_tree().create_timer(2.5).timeout
	await _shot("00_terms")
	var terms := _ui.current() as TermsPanel
	var loader := _scene._loading_screen
	_check(terms != null and get_tree().paused and _scene.is_loading() and loader.visible, "the terms lie on the loading screen")
	if terms == null:
		return _finish()
	_check(loader.layer < _ui.layer and loader._progress_bar.value < 50.0
		and loader._progress_bar.get_global_rect().end.y < (terms.get_node("Center/Panel") as Control).global_position.y, "its bar waits, in sight above them")
	_tap(Vector2(300, 300))
	await _back()
	_check(_ui.is_exit_confirmation_open() and _ui.current() == terms, "a tap beside them does nothing, the back key asks whether to leave the game")
	await _back()
	_check(not _ui.is_exit_confirmation_open() and _ui.current() == terms and get_tree().paused, "Stay leads back to the terms")
	_check(loader._progress_bar.value < 50.0, "and the bar still waits")
	terms._accept.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	await _shot("00_terms_accepted")
	_check(_ui.current() == null and loader.visible and loader.layer > _ui.layer, "accepted: they are gone, the loading goes on")
	var home := await _wait_home()
	_check(loader._progress_bar.value == 100.0 and not loader.visible and not get_tree().paused, "the bar is full, then comes the map")
	_check(home != null, "Home map opens")
	if home == null:
		return _finish()
	_check(saved.get_value(SettingsPanel.MUSIC_KEY, 1.0) == 0.0 and saved.get_value(SettingsPanel.SOUNDS_KEY, 1.0) == 0.0
		and saved.get_value(SettingsPanel.OLD_MUTE_KEY, null) == null and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and not _audio.is_muted(),
		"the old sound switch, off: now both sliders are at 0")
	saved.set_value(SettingsPanel.MUSIC_KEY, volumes[0])
	saved.set_value(SettingsPanel.SOUNDS_KEY, volumes[1])
	SettingsPanel.apply_saved(saved, _audio, _registry.get_service(&"haptics"))
	saved.load_game()
	_check(saved.get_value(TermsPanel.ACCEPTED_KEY, false) == true, "the yes is on the disk")
	_scene._launching = true   # the next start of the game
	_scene.go_to("res://game/scenes/Home/Home.tscn")
	await _frames(2)
	home = await _wait_home()
	await _frames(60)
	_check(_ui.current() == null and not _scene.launch_held, "at the next start they do not come again")
	await _shot("01_map")
	var globe: GlobeMap = home._globe
	_check(globe._doors.size() == home.level_catalog.get_level_count(), "one door per level")
	_check(globe._road_end > GlobeMap.door_distance(globe._doors.size() - 1), "the road grows past the last door, so new levels need only a catalog entry")
	var doors_match := home._save != null
	for i in globe._doors.size():
		doors_match = doors_match and globe.door(i).texture_normal == home._door_texture(i)
	_check(doors_match, "doors drawn from the save (open / cleared / chained)")
	var door_rect: Rect2 = globe.door(home._selected).get_global_rect()
	_check(get_viewport().get_visible_rect().encloses(door_rect) and door_rect.end.y < home._sheet.get_global_rect().position.y, "selected door is on screen above the sheet")
	var sheet_rect: Rect2 = home._sheet.get_global_rect()
	_check(absf(sheet_rect.end.y - get_viewport().get_visible_rect().size.y) < 2.0, "sheet sits on the screen bottom after sliding up")

	var locked := -1
	for i in globe._doors.size():
		if not home._is_unlocked(i):
			locked = i
			break
	if locked >= 0:
		globe.door(locked).pressed.emit()
		await _frames(20)
		await _shot("02_locked_door")
		_check(home.play_button.disabled and home._status.text.begins_with("Clear"), "locked door: Play disabled, says what opens it")
	else:
		# Every level is cleared in this save: show door 2 as a fresh player sees it, without touching the save.
		var save: SaveManager = home._save
		home._save = null
		globe.door(1).texture_normal = home._door_texture(1)
		globe.door(1).pressed.emit()
		await _frames(20)
		await _shot("02_locked_door")
		_check(home.play_button.disabled and home._status.text.begins_with("Clear"), "locked door (no-save view): Play disabled, says what opens it")
		await _frames(30)
		_check(globe.door(1).get_global_rect().end.y < home._sheet.get_global_rect().position.y, "tapped door scrolls clear of the sheet")
		home._save = save
		globe.door(1).texture_normal = home._door_texture(1)

	# 2. Play level 1
	globe.door(0).pressed.emit()
	await _frames(5)
	_check(not home.play_button.disabled, "door 1 selected: Play enabled")
	home.play_button.pressed.emit()
	var feature := await _wait_feature(0)
	_check(feature != null, "Play loads Level 1")
	if feature == null:
		return _finish()
	await _frames(60)
	await _shot("03_hud")

	# 3. Burning: one ring, over his head
	feature.sensor.exposure = 55.0
	await _frames(3)
	await _shot("04_ring_55")
	_check(feature.dracula.burn_ring.visible, "the ring over his head shows that he burns")
	feature.sensor.exposure = 0.0
	await _frames(3)
	_check(not feature.dracula.burn_ring.visible, "no ring when he is safe")

	# 4. Pause sheet: Resume, Restart, Home
	var pause := await _open_pause(feature)
	_check(pause != null, "Pause sheet opens")
	if pause:
		await _shot("06_pause")
		_check(get_tree().paused, "game paused under the sheet")
		pause._on_resume_pressed()
		await _frames(10)
		_check(not get_tree().paused and not (_ui.current() is PausePanel), "Resume closes the sheet")
	pause = await _open_pause(feature)
	if pause:
		var old_id := feature.get_instance_id()
		pause.retry_requested.emit()
		feature = await _wait_feature(old_id)
		_check(feature != null, "Restart reloads the level")
		if feature == null:
			return _finish()
		await _frames(30)
	# 4b. Settings from Pause: sides and sun control move at once, closing leads back to Pause
	pause = await _open_pause(feature)
	if pause:
		pause.settings_requested.emit()
		await _frames(30)
		var sheet := _ui.current() as SettingsPanel
		_check(sheet != null and not pause.visible, "Settings opens over Pause")
		if sheet:
			await _frames(3)
			await _shot("06b_settings")
			var esc := InputEventAction.new()
			esc.action = "pause_run"
			esc.pressed = true
			Input.parse_input_event(esc)
			await _frames(3)
			_check(get_tree().paused and feature.state == ShadowRunFeature.LevelState.PAUSED, "the pause key does not resume under Settings")
			if _ui.current() == sheet:
				sheet.close()
			await _frames(5)
			_check(_ui.current() == pause and pause.visible, "Done leads back to Pause")
		pause.home_requested.emit()
		home = await _wait_home()
		_check(home != null, "Home from Pause returns to the map")
		if home == null:
			return _finish()
		await _frames(40)

	# 5. Settings from the map (everything restored afterwards)
	var haptics := get_tree().root.get_node("ServiceRegistry").get_service(&"haptics") as HapticsManager
	home.get_node("%SettingsButton").pressed.emit()
	await _frames(30)
	var settings := _ui.current() as SettingsPanel
	_check(settings != null and get_tree().paused, "Settings opens over a still map")
	if settings:
		await _shot("07b_settings_map")
		var rows := {settings.vibration: haptics.is_enabled, settings.calm: func() -> bool: return UiMotion.reduced}
		for row: Button in rows:
			var was: bool = row.button_pressed
			_check(was == rows[row].call(), "%s shows the real state" % row.name)
			row.button_pressed = not was
			_check(rows[row].call() == not was and row.text == ("Off" if was else "On"), "%s applies at once" % row.name)
			SettingsPanel.apply_saved(home._save, _audio, haptics)
			_check(rows[row].call() == not was, "%s is saved" % row.name)
			row.button_pressed = was
		settings.get_node("%CreditsButton").pressed.emit()
		await _frames(40)
		var credits := _ui.current() as CreditsPanel
		_check(credits != null and not settings.visible and "Permission is hereby granted" in credits.get_node("%Licence").text, "Credits open over Settings, with the engine's licence")
		await _shot("07e_credits")
		var scroll := credits.get_node("Center/Panel/VBox/Scroll") as ScrollContainer
		scroll.scroll_vertical = 100000
		await _frames(3)
		await _shot("07f_credits_end")
		_check(scroll.scroll_vertical > 0 and get_viewport().get_visible_rect().encloses((credits.get_node("Center/Panel") as Control).get_global_rect()), "they scroll, and the sheet is on the screen")
		await _back()
		_check(_ui.current() == settings and settings.visible, "back leads to Settings")
		settings.close()
		await _frames(3)
		_check(not get_tree().paused, "the map runs again")

	# 5c. The wardrobe (drops and capes are restored afterwards)
	var save := home._save
	var keys: Array[String] = [Wardrobe.WORN_KEY, Wardrobe.OWNED_KEY, Wardrobe.SPENT_KEY, LevelProgress.DROPS_KEY]
	var kept := keys.map(func(key: String) -> Variant: return save.get_value(key, null))
	for key in keys:
		save.delete_value(key)
	save.set_value(LevelProgress.DROPS_KEY, {"1": 3, "2": 3})
	_scene.go_to("res://game/scenes/Home/Home.tscn")
	await _frames(2)
	home = await _wait_home()
	_check(home.get_node("%PurseDrops").text == "6" and home.get_node("%NewCape").visible, "the map shows 6 drops and a cape he can buy")
	await _frames(60)
	await _shot("07c_map")
	var shelf: BaseButton = home.get_node("%WardrobeButton")
	_check(minf(shelf.size.x, shelf.size.y) >= 110.0 and get_viewport().get_visible_rect().encloses(shelf.get_global_rect()) and shelf.get_global_rect().end.y < home._sheet.get_global_rect().position.y,
		"the wardrobe's button is big enough and stands on the sheet's edge")
	globe = home._globe   # the map was opened anew
	var hidden: Array[String] = []
	for i in globe._doors.size():
		home._select(i)
		globe.focus(i, false)
		await _frames(2)
		for k in globe._doors.size():
			var door := globe.door(k).get_global_rect()
			var over := door.intersection(shelf.get_global_rect()).get_area()
			if over > door.get_area() * 0.1:   # less is only the glow at its rim
				hidden.append("door %d with %d chosen" % [k + 1, i + 1])
	_check(hidden.is_empty(), "the button hides no door and no number: %s" % [hidden])
	await _check_sheet(shelf, "the wardrobe", "07d_wardrobe")
	shelf.pressed.emit()
	await _frames(40)   # until the sheet has slid up
	var wardrobe := _ui.current() as WardrobePanel
	var wine := wardrobe._rows.get_child(1) as Button
	_check(not wine.disabled and wine.get_node("State").text == "Buy for\n5 drops" and wardrobe._rows.get_child(2).disabled and wardrobe._rows.get_child(2).get_node("State").text == "4 more\ndrops", "6 drops: the first cape can be bought, the next one says what is missing")
	wine.pressed.emit()
	_check(Wardrobe.worn(save).id == "wine" and wine.button_pressed and not wardrobe._rows.get_child(0).button_pressed and wardrobe.get_node("%Drops").text == "1", "a tap buys the cape and puts it on")
	await _shot("07g_bought")
	_check(wardrobe._rows.get_children().all(func(row: Control) -> bool: return row.visible and get_viewport().get_visible_rect().encloses(row.get_global_rect())), "all five capes are on the sheet")
	wardrobe.close()
	await _frames(3)
	_check(home.get_node("%PurseDrops").text == "1" and not home.get_node("%NewCape").visible, "the map shows the drops that are left")
	for i in keys.size():
		if kept[i] == null:
			save.delete_value(keys[i])
		else:
			save.set_value(keys[i], kept[i])
	save.save_game()

	# 6. The back key: on the map it asks about the game, in a level about the level
	await _back()
	await _shot("08_exit")
	_check(_ui.is_exit_confirmation_open() and _ui._exit_popup.get_node("%Title").text == "Exit the game?", "back on the map: exit the game?")
	_ui._exit_popup._on_no_pressed()
	await _frames(10)
	_check(not _ui.is_exit_confirmation_open(), "Stay closes it")
	home._select(0)
	home.play_button.pressed.emit()
	await _back()
	_check(not _ui.is_exit_confirmation_open(), "back does nothing while a level loads")
	feature = await _wait_feature(0)
	await _back()
	await _shot("08b_exit_level")
	_check(_ui.is_exit_confirmation_open() and _ui._exit_popup.get_node("%Title").text == "Exit the level?" and get_tree().paused, "back in a level: exit the level?")
	_ui._exit_popup._on_no_pressed()
	await _frames(10)
	_check(feature.state == ShadowRunFeature.LevelState.PLAYING and not get_tree().paused and get_tree().current_scene is ShadowLevel, "Stay: he plays on")
	await _back()
	_ui._exit_popup._on_yes_pressed()
	home = await _wait_home()
	_check(home != null and not get_tree().paused and not _ui.leave_level.is_valid(), "Exit leads to the map, and there back means the game again")
	if home == null:
		return _finish()

	# 7. Game Over sheet, and the win sheet of the last level
	home._select(0)
	home.play_button.pressed.emit()
	feature = await _wait_feature(0)
	if feature:
		for last: bool in [false, true]:
			_ui.push_packed(feature.level_complete_panel)
			var won := _ui.current() as LevelCompletePanel
			won.show_result("Sunrise Run", 16, not last)
			_check(won._home.visible == not last and won._retry.visible and won._next.text == ("Finish" if last else "Next level"), "the win sheet of %s" % ("the last level: Finish and Retry, no Home" if last else "any other level: Next level, Retry, Home"))
			_ui.pop()
		await _frames(30)
		feature._on_death_finished("sunlight")
		await _frames(40)
		await _shot("09_game_over")
		_check(_ui.current() is GameOverPanel, "Game Over sheet opens")
		await _back()
		_check(await _wait_home() != null, "back on Game Over leads to the map")
	_finish()

## Opens the sheet of a map button: a tap beside it closes it, a tap on it does not, Android's back button does.
func _check_sheet(button: BaseButton, what: String, picture: String) -> void:
	button.pressed.emit()
	await _frames(40)
	_check(_ui.current() != null and get_tree().paused, "%s opens over a still map" % what)
	await _shot(picture)
	_tap(Vector2(300, 300))
	await _frames(3)
	_check(_ui.current() == null and not get_tree().paused, "a tap beside %s closes it" % what)
	button.pressed.emit()
	await _frames(40)
	_tap((_ui.current().get_node("Center/Panel") as Control).get_global_rect().get_center())
	await _frames(3)
	_check(_ui.current() != null, "a tap on %s leaves it open" % what)
	_ui._handle_back_request()
	await _frames(3)
	_check(_ui.current() == null and not _ui.is_exit_confirmation_open() and not get_tree().paused, "Android's back button closes %s" % what)

## The phone's back key, and time for what it opens (UIManager takes one press in 0.35 s).
func _back() -> void:
	await get_tree().create_timer(0.4).timeout
	_ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().create_timer(0.5).timeout

func _tap(at: Vector2) -> void:
	for down in [true, false]:
		_finger(at, down)

func _finger(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = get_viewport().get_final_transform() * at
	event.global_position = event.position
	Input.parse_input_event(event)

func _open_pause(feature: ShadowRunFeature) -> PausePanel:
	feature.request_pause()
	await _frames(40)
	return _ui.current() as PausePanel

func _wait_home() -> HomeScene:
	for i in 900:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs is HomeScene and cs.is_node_ready() and not _scene.is_loading():
			return cs
	return null

func _wait_feature(previous_id: int) -> ShadowRunFeature:
	for i in 900:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs is ShadowLevel:
			var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
			if f and f.is_story_card_open():   # act card on a fresh save
				f.close_story_card()
			if f and f.get_instance_id() != previous_id and f.is_running():
				return f
	return null

func _finish() -> void:
	print("MapPlayTest: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures else 0)
