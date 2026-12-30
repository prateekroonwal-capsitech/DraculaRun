extends Node

## Play-test of the Night Road UI through the real game: boots GameService, opens the map,
## taps a locked and an open door, plays Level 1, drives the exposure ring, opens Pause
## (Resume, Restart, Home), the sound toggle, Exit and Game Over. Saves a PNG per step.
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

	# 1. Map
	_scene.go_to("res://game/scenes/Home/Home.tscn")
	var home := await _wait_home()
	_check(home != null, "Home map opens")
	if home == null:
		return _finish()
	await _frames(60)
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

	# 5. Sound toggle (restored afterwards)
	var was_muted := _audio.is_muted()
	home._sound.pressed.emit()
	await _frames(2)
	_check(_audio.is_muted() != was_muted and home._sound.texture_normal == (home.sound_off if _audio.is_muted() else home.sound_on), "sound toggle flips mute and icon")
	await _shot("07_sound_toggled")
	home._sound.pressed.emit()
	await _check_sound_switch(home._sound, "the map's sound button")

	# 5b. Settings from the map (everything restored afterwards)
	var haptics := get_tree().root.get_node("ServiceRegistry").get_service(&"haptics") as HapticsManager
	home.get_node("%SettingsButton").pressed.emit()
	await _frames(30)
	var settings := _ui.current() as SettingsPanel
	_check(settings != null and get_tree().paused, "Settings opens over a still map")
	if settings:
		await _shot("07b_settings_map")
		var rows := {settings.sound: func() -> bool: return not _audio.is_muted(), settings.vibration: haptics.is_enabled, settings.calm: func() -> bool: return UiMotion.reduced}
		for row: Button in rows:
			var was: bool = row.button_pressed
			_check(was == rows[row].call(), "%s shows the real state" % row.name)
			row.button_pressed = not was
			_check(rows[row].call() == not was and row.text == ("Off" if was else "On"), "%s applies at once" % row.name)
			SettingsPanel.apply_saved(home._save, _audio, haptics)
			_check(rows[row].call() == not was, "%s is saved" % row.name)
			row.button_pressed = was
		await _check_sound_switch(settings.sound, "the sound switch in Settings")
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

	# 6. Exit sheet
	_ui.show_exit_confirmation()
	await _frames(40)
	await _shot("08_exit")
	_check(_ui.is_exit_confirmation_open(), "Exit sheet opens on the map")
	_ui._exit_popup._on_no_pressed()
	await _frames(10)
	_check(not _ui.is_exit_confirmation_open(), "Stay closes it")

	# 7. Game Over sheet
	home._select(0)
	home.play_button.pressed.emit()
	feature = await _wait_feature(0)
	if feature:
		await _frames(30)
		feature._on_death_finished("sunlight")
		await _frames(40)
		await _shot("09_game_over")
		_check(_ui.current() is GameOverPanel, "Game Over sheet opens")
		(_ui.current() as GameOverPanel).home_requested.emit()
		_check(await _wait_home() != null, "Home from Game Over")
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

## Two real taps, so it ends as it was: the tap is heard when the sound comes on, not when it goes off.
func _check_sound_switch(button: Control, what: String) -> void:
	var heard := [0]   # counted when it is over: saving the setting can take longer than the tap lasts
	for p: AudioStreamPlayer in _audio._sfx_pool:
		p.finished.connect(func() -> void: heard[0] += int(p.stream == UiMotion.TAP and not _audio.is_muted()))
	for i in 2:
		await get_tree().create_timer(0.5).timeout   # the last tap is over
		heard[0] = 0
		_finger(button.get_global_rect().get_center(), true)
		await get_tree().create_timer(0.2).timeout   # a finger rests longer than the tap lasts (0.09 s)
		_finger(button.get_global_rect().get_center(), false)
		await get_tree().create_timer(0.5).timeout
		_check((heard[0] > 0) == not _audio.is_muted(), "%s goes %s: %s" % [what, "off" if _audio.is_muted() else "on", "a tap" if heard[0] > 0 else "silent"])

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
