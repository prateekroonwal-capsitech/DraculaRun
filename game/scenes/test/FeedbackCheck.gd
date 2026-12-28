extends Node

## The village answers the player (round 2 of the work list): level 1 played with thumbs, and each sound must come at its
## moment and only then. Then the burn, a guard on his heels, the settings' two volume sliders and the buttons' tap.
##   godot --headless --path . res://game/scenes/test/FeedbackCheck.tscn                       (about 1 min)
##   godot --path . --resolution 432x936 --fixed-fps 30 --write-movie x.avi res://game/scenes/test/FeedbackCheck.tscn -- --film   (level 1 only, with sound)
## Test harness only: it may use ServiceRegistry.

var _bad := 0
var _film := false
var _audio: AudioManager
var _heard := {}          # file name -> seconds it was started at
var _was := {}            # player -> where it was
var _clock := 0.0

func _ready() -> void:
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_film = "--film" in OS.get_cmdline_user_args()
	_run.call_deferred()

## Every start of a pooled sound: a player whose place jumped back, or that has just begun.
func _process(delta: float) -> void:
	_clock += delta
	if _audio == null:
		return
	for p in _audio._sfx_pool:
		var at := p.get_playback_position() if p.playing else INF
		if p.playing and at < _was.get(p, INF):
			var file := p.stream.resource_path.get_file().get_basename() if p.stream.resource_path.get_file() != "" and not "::" in p.stream.resource_path else "step"
			_heard.get_or_add(file, []).append(_clock)
			if _film:
				print("%6.2f %s" % [_clock, file])
		_was[p] = at

func _count(file: String) -> int:
	return _heard.get(file, []).size()

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	_audio = registry.get_service(&"audio") as AudioManager
	var scene := registry.get_service(&"scene") as SceneManager
	var save := registry.get_service(&"save") as SaveManager
	var haptics := registry.get_service(&"haptics") as HapticsManager
	SettingsPanel.apply_saved(save, _audio, haptics)
	var f := await _open(scene, "Intro01")
	await _play_level_one(f)
	if not _film:
		f = await _open(scene, "Intro05")
		await _burn_and_guard(f)
		await _sliders(f, save, haptics)
	print("FeedbackCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

func _open(scene: SceneManager, level_name: String) -> ShadowRunFeature:
	while scene.is_loading():
		await get_tree().process_frame
	scene.go_to("res://game/scenes/gameplay/shadow_run/levels/%s.tscn" % level_name)
	while true:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel and cs.name == level_name else null
		if f == null:
			continue
		if f.is_story_card_open():
			f.close_story_card()
		if not _film and f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING and not scene.is_loading() and not f.run_camera.is_intro_playing():
			return f
	return null

## Pushes the walking stick: straight up, or along the way to `goal`.
func _thumb(seconds: float, f: ShadowRunFeature, goal: Variant = null, until: Callable = func() -> bool: return false) -> void:
	var view := get_viewport().get_visible_rect().size
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	f.begin_drag_at(p0)
	var t := _clock
	var dir := Vector2(0.0, -1.0)
	while _clock - t < seconds and not until.call():
		if goal != null:
			dir = _way(f, goal, dir)
		f.drag_to(p0 + dir * minf((_clock - t) / 0.15, 1.0) * 160.0)
		await get_tree().process_frame
	f.end_drag_at(p0 + dir * 160.0)

func _way(f: ShadowRunFeature, goal: Vector3, last: Vector2) -> Vector2:
	var g := f.level.grid
	var here := f.dracula.global_position
	var path := g.find_path(g.nearest_walkable(g.cell_at(here), 1), g.nearest_walkable(g.cell_at(goal), 4))
	if path.is_empty() or path.cells.size() < 2:
		return last
	var to := g.cell_center(path.cells[mini(6, path.cells.size() - 1)]) - here
	return Vector2(to.x, to.z).normalized() if to.length() > 0.2 else last

func _play_level_one(f: ShadowRunFeature) -> void:
	var fb := f._feedback
	var him := f.dracula
	await _wait(1.2 if _film else 0.3)
	_check(_audio._music_player.playing and _audio._music_player.stream == fb.music, "the music plays")
	_check(_count("step") == 0, "no steps while he stands")
	# He runs up the lane until the sun stops him, and pushes on.
	var from := _clock
	await _thumb(7.0, f, null, func() -> bool: return _count("tss") > 0)
	var took := _clock - from
	_check(_count("step") >= 5 and _count("step") <= took * 7.0, "steps while he runs (%d in %.1f s)" % [_count("step"), took])
	_check(_count("cloak") == 1, "the cloak once as he starts to run (%d)" % _count("cloak"))
	_check(_count("crow") == 1, "a crow flew up as he passed (%d)" % _count("crow"))
	_check(_count("tss") == 1 and him.body_visual.get("animation_tree") != null, "he shies back from the edge (%d)" % _count("tss"))
	_check(_count("note") == 0 and _count("chime") == 0, "no sun sounds before the sun turns")
	await _thumb(1.8, f)
	_check(_count("tss") == 1, "only once while he stands there (%d)" % _count("tss"))
	var steps := _count("step")
	await _wait(0.8)
	_check(_count("step") == steps, "no steps while he stands at the edge")
	# The sun: a stone slides, notes climb; the chime waits until the thumb lets go.
	var js := f.hud.get_joystick()
	_check(not f.hud.is_sun_locked(), "the sun can be turned here")
	js.press_at(js.rest_point())
	var stone_heard := false
	for k in 45:
		js.move_to(js.rest_point() + Vector2(-160.0 * minf(k / 30.0, 1.0), 0.0))
		await get_tree().process_frame
		stone_heard = stone_heard or fb.stone.playing
	await _wait(0.5)
	_check(stone_heard, "the stone slides while the sun turns")
	_check(_count("note") >= 2, "notes as it turns (%d)" % _count("note"))
	_check(_count("chime") == 0, "no chime while the thumb holds the sun")
	js.release()
	await _until(func() -> bool: return _count("chime") > 0, 2.0)
	_check(_count("chime") == 1, "one chime: a new way is open (%d)" % _count("chime"))
	await _wait(1.0)
	_check(not fb.stone.playing, "the stone rests")
	# On to the crypt; behind him a house goes dark.
	await _thumb(9.0, f, f.level.goal.global_position, func() -> bool: return f.state == ShadowRunFeature.LevelState.WON)
	if f.state != ShadowRunFeature.LevelState.WON:
		f.move_to(f.level.goal.global_position)
		await _until(func() -> bool: return f.state == ShadowRunFeature.LevelState.WON, 8.0)
	_check(_count("shutter") >= 1 and _count("shutter") <= 2, "a house on his way goes dark (%d)" % _count("shutter"))
	await _until(func() -> bool: return f._ui.current() is LevelCompletePanel, 8.0)
	_check(_count("door_creak") == 1, "the door creaks (%d)" % _count("door_creak"))
	_check(_count("door_thud") == 1, "and falls shut (%d)" % _count("door_thud"))
	_check(_count("win_tune") == 1 and _count("wings") >= 1, "the tune and the bats")
	var notes := _count("note")
	await _wait(2.2)
	var lit := f.sun_turns()
	_check(_count("note") - notes == LevelProgress.stars_for(lit, f.level.par_sun_turns, f.level.min_sun_turns), "a note for each moon (%d)" % (_count("note") - notes))
	_check(_count("sigh") == 0 and _count("door_rattle") == 0, "no sigh and no rattle: he never burned")
	await _wait(2.0)

## Level 3: he stands in the sun, then is safe again; the guard gets suspicious; a locked door.
func _burn_and_guard(f: ShadowRunFeature) -> void:
	_heard.clear()
	var fb := f._feedback
	f.sun_guard_enabled = false
	for v in f.villagers():
		v.set_active(false)
	var shade := f.dracula.global_position
	var sunny := Vector3.INF
	for i in f.level.grid.cell_count():
		@warning_ignore("integer_division")
		var c := Vector2i(i % f.level.grid.cols, i / f.level.grid.cols)
		if not f.level.grid.is_solid(c) and not f.level.grid.is_shaded(c):
			var p := f.level.grid.cell_center(c)
			if p.distance_to(shade) < sunny.distance_to(shade):
				sunny = p
	f.dracula.place_at(sunny, 0.0)
	await _until(func() -> bool: return f.sensor.exposure > 40.0, 5.0)
	_check(fb.hiss.playing, "his skin hisses in the sun")
	_check(fb._tense and fb.strings.playing, "the strings pluck while he burns")
	f.dracula.place_at(shade, 0.0)
	await _until(func() -> bool: return _count("sigh") > 0, 3.0)
	_check(_count("sigh") == 1, "he sighs when he is safe again (%d)" % _count("sigh"))
	await _wait(3.2)
	_check(not fb.hiss.playing and not fb._tense, "then it is quiet")
	_check(is_equal_approx(_audio._music_player.volume_db, fb.music_db), "and the music is back (%.1f dB)" % _audio._music_player.volume_db)
	f.villagers()[0].state = VillagerController.State.SUSPICIOUS
	await _wait(0.4)
	_check(fb._tense and fb.strings.playing, "the strings pluck when a guard suspects him")
	f.villagers()[0].state = VillagerController.State.IDLE
	await _wait(3.2)
	_check(not fb._tense and not fb.strings.playing, "and stop when he has lost interest")
	f.level.goal.rattle()
	await _wait(0.1)
	_check(_count("door_rattle") == 1, "a locked door rattles")

func _sliders(f: ShadowRunFeature, save: SaveManager, haptics: HapticsManager) -> void:
	f._ui.push_packed(HomeScene.SETTINGS_PANEL)
	var panel := f._ui.current() as SettingsPanel
	panel.setup(save, haptics)
	for row: Array in [[panel.music, SettingsPanel.MUSIC_KEY, &"Music"], [panel.sounds, SettingsPanel.SOUNDS_KEY, &"SFX"]]:
		var bar: HSlider = row[0]
		var bus := AudioServer.get_bus_index(row[2])
		bar.value = 0.5
		_check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.25) and not AudioServer.is_bus_mute(bus), "%s: half the slider" % row[2])
		bar.value = 0.0
		_check(AudioServer.is_bus_mute(bus) and is_zero_approx(float(save.get_value(row[1], 1.0))), "%s: silent at 0, and saved" % row[2])
		bar.value = 1.0
		_check(not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_linear(bus), 1.0), "%s: full again" % row[2])
	var taps := _count("tap")
	panel.vibration.button_down.emit()
	await _wait(0.1)
	_check(_count("tap") == taps + 1, "a button taps")

func _until(cond: Callable, seconds: float) -> void:
	var t := _clock
	while _clock - t < seconds and not cond.call():
		await get_tree().process_frame

func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)

func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1
