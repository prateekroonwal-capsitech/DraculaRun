extends Node

## Play-test of the Night Road UI through the real game: boots GameService, opens the map,
## taps a locked and an open door, plays Level 1, drives the exposure ring, opens Pause
## (Resume, Restart, Home), the sound toggle, Exit and Game Over. Saves a PNG per step.
## Needs a display (screenshots):
##   godot --path . --resolution 540x1170 res://game/scenes/test/MapPlayTest.tscn -- --out=C:/tmp/play
## Exit code 0 = every check passed. Test harness only: it may use ServiceRegistry.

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
	print(("ok:   " if ok else "FAIL: ") + msg)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])

func _run() -> void:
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

	home.unlock_all_levels = false   # the lock checks below need real locks (playtest builds unlock all)
	for i in globe._doors.size():
		globe.door(i).texture_normal = home._door_texture(i)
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

	# 3. Exposure ring
	var meter := feature.get_tree().current_scene.find_child("ExposureMeter", true, false) as ExposureMeter
	_check(meter != null, "HUD has the exposure ring")
	if meter:
		_bus.sun_exposure_changed.emit(55.0)
		await _frames(2)
		await _shot("04_ring_55")
		_check(is_equal_approx(meter.value, 55.0), "ring value follows exposure")
		_bus.sun_exposure_changed.emit(92.0)
		await _frames(2)
		await _shot("05_ring_92")
		_check(meter.tint_progress.g < 0.3, "ring turns red near burning")
		_bus.sun_exposure_changed.emit(0.0)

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
			var hud := feature.hud
			var mid := hud.get_play_view_rect().get_center()
			var left := mid - Vector2(mid.x * 0.5, 0.0)
			sheet.sides.button_pressed = true
			await _frames(3)
			await _shot("06b_settings")
			_check(hud.get_joystick().contains(left) and hud.get_hide_button().anchor_left == 0.0, "swapped: the sun and Hide are on the left")
			_check(bool(feature._save.get_value(SettingsPanel.SWAP_SIDES_KEY, false)), "swapped sides are saved")
			sheet.sides.button_pressed = false
			_check(not hud.get_joystick().contains(left) and hud.get_hide_button().anchor_left == 1.0, "swapped back")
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
		settings.close()
		await _frames(3)
		_check(not get_tree().paused, "the map runs again")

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
