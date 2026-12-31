extends Node

## The village answers the player (rounds 2 and 3 of the work list): level 1 played with thumbs, and each sound must come at
## its moment and only then. Level 3: the burn, the guard, the hay, the bite, the settings' volume sliders and the buttons'
## tap. Level 5: the key and the lock. In real time (no --fixed-fps): sounds last as long as they last.
##   godot --headless --path . res://game/scenes/test/FeedbackCheck.tscn       (about 1 min; -- --only=1, 3 or 5: one level)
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
			var file := p.stream.resource_path.get_slice("::", 1) if "::" in p.stream.resource_path else p.stream.resource_path.get_file().get_basename()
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
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	if only in ["", "1"]:
		await _play_level_one(await _open(scene, "Intro01"))
	if not _film and only in ["", "3"]:
		var f := await _open(scene, "Intro05")
		await _burn_and_guard(f)
		await _hide_and_bite(f)
		await _sliders(f, save, haptics)
	if not _film and only in ["", "5"]:
		var with_cat := await _open(scene, "Intro03")
		await _cat(with_cat)
		await _key_and_lock(await _open(scene, "Intro03"))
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
func _thumb(seconds: float, f: ShadowRunFeature, goal: Variant = null, until: Callable = func() -> bool: return false, way := Vector2.UP) -> void:
	var view := get_viewport().get_visible_rect().size
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	f.begin_drag_at(p0)
	var t := _clock
	var dir := way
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
	_check(_count("Steps") == 0, "no steps while he stands")
	# He runs up the lane and out into the sun.
	var from := _clock
	await _thumb(7.0, f, null, func() -> bool: return _count("sun_catch") > 0)
	var took := _clock - from
	_check(_count("Steps") >= 5 and _count("Steps") <= took * 7.0, "steps while he runs (%d in %.1f s)" % [_count("Steps"), took])
	_check(_count("cloak") == 1, "the cloak once as he starts to run (%d)" % _count("cloak"))
	_check(_count("crow") == 1, "a crow flew up as he passed (%d)" % _count("crow"))
	_check(_count("sun_catch") == 1 and him.body_visual.get("animation_tree") != null, "the sun singes him as he steps out (%d)" % _count("sun_catch"))
	_check(_count("note") == 0 and _count("chime") == 0, "no sun sounds before the sun turns")
	var out := him.global_position
	await _thumb(0.2, f)
	_check(him.global_position.distance_to(out) > 0.3 and _count("sun_catch") == 1, "he walks on in the sun (%.1f m), singed once (%d)" % [him.global_position.distance_to(out), _count("sun_catch")])
	await _thumb(1.6, f, null, func() -> bool: return false, Vector2.DOWN)
	await _wait(0.6)
	var steps := _count("Steps")
	await _wait(0.8)
	_check(_count("Steps") == steps and f.sensor.exposure_fraction == 0.0, "back in the shade he stands: no steps")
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
	var lit := LevelProgress.moons(LevelProgress.reached_goals(f._save, f._entry_id))
	_check(lit > 0 and _count("note") - notes == lit, "a note for each moon (%d)" % (_count("note") - notes))
	_check(_count("sigh") == 1 and _count("door_rattle") == 0, "one sigh, when he was back in the shade; the door never rattled (%d, %d)" % [_count("sigh"), _count("door_rattle")])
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
	_check(fb.fire.playing, "the fire crackles while he burns")
	_check(fb._tense and fb.strings.playing, "the strings pluck while he burns")
	f.dracula.place_at(shade, 0.0)
	await _until(func() -> bool: return _count("sigh") > 0, 3.0)
	_check(_count("sigh") == 1, "he sighs when he is safe again (%d)" % _count("sigh"))
	await _wait(3.2)
	_check(not fb.fire.playing and not fb._tense, "then it is quiet")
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

## Level 3: the hay, the guard's steps, "?", "!", the bite, the stars, the snore.
func _hide_and_bite(f: ShadowRunFeature) -> void:
	var fb := f._feedback
	var g := f.villagers()[0]
	var spot := f.hide_spots()[0]
	var music := AudioServer.get_bus_index(&"Music")
	f.sensor.set_active(false)
	f.dracula.place_at(spot.entry_position(), 0.0)
	f._enter_hide(spot)
	await _wait(0.4)
	_check(_count("rustle") == 1 and fb.eyes.visible and AudioServer.is_bus_effect_enabled(music, 0), "the hay rustles, his eyes look out, the street sounds dull")
	g.start_near = 0.0
	g.meter_value = 0.0
	g.state = VillagerController.State.PATROL
	g.set_active(true)
	await _until(func() -> bool: return _count("GuardSteps") > 3, 9.0)
	_check(_count("GuardSteps") > 3, "the guard's boots are heard (%d)" % _count("GuardSteps"))
	f._leave_hide()
	await _wait(0.2)
	_check(_count("rustle") == 2 and not fb.eyes.visible and not AudioServer.is_bus_effect_enabled(music, 0), "out again")
	g.set_target_hidden(true)
	g.meter_value = 0.6
	g._set_state(VillagerController.State.SUSPICIOUS)
	await _wait(0.6)
	_check(_count("hm") == 1 and g.meter_label.visible and g.meter_label.text == "?" and g.meter_label.scale.is_equal_approx(Vector3.ONE), "\"?\" and one \"hm?\" (%d)" % _count("hm"))
	g._set_state(VillagerController.State.ALERT)
	await _wait(0.6)
	_check(_count("spotted") == 1 and g.meter_label.text == "!" and is_equal_approx(g.meter_label.position.y, g._mark_y), "\"!\" jumps up and lands again (%d)" % _count("spotted"))
	g._set_state(VillagerController.State.PATROL)
	g.meter_value = 0.0
	g.set_target_hidden(false)
	await _until(func() -> bool:
		f.dracula.place_at(g.global_position - g.global_basis.z * 1.3, g.rotation.y + PI)
		return g.state == VillagerController.State.CHARMED, 4.0)
	await _wait(1.0)
	_check(_count("bite") == 1 and g.stars.visible and not g.meter_label.visible, "the bite, and stars circle over him (%d)" % _count("bite"))
	_check(_count("snore") == 0, "no snore while they do")
	await _until(func() -> bool: return _count("snore") > 0, 8.0)
	_check(_count("snore") > 0 and not g.stars.visible and g.meter_label.text == "z", "then he snores")

## Level 5: the key flies into the top bar; at the crypt the lock falls off.
func _key_and_lock(f: ShadowRunFeature) -> void:
	_heard.clear()
	for v in f.villagers():
		v.set_active(false)
	var goal := f.level.goal
	_check(f.hud._keys.visible and f.hud._key_icon.modulate != Color.WHITE and goal.lock_mark.visible, "a dark key in the top bar, a lock on the door")
	f.dracula.place_at(f._keys[0].global_position + Vector3(0.0, 0.0, 1.5), 0.0)
	await _wait(1.0)
	f._keys[0]._on_body_entered(null)
	await _wait(0.3)
	_check(_count("key") == 1 and f.hud._flying_key.visible, "a jingle, and the key flies (%d)" % _count("key"))
	await _wait(1.2)
	_check(not f.hud._flying_key.visible and f.hud._key_icon.modulate == Color.WHITE, "it stays in the top bar")
	_check(goal.keys_left == 0 and goal.lock_mark.visible, "the lock still hangs on the door")
	var hung := goal.lock_mark.transform
	for side: float in [-1.0, 1.0]:
		goal.lock_mark.transform = hung
		goal.unlock(side)
		var lowest := INF
		var t := _clock
		while _clock - t < 1.6:
			await get_tree().process_frame
			lowest = minf(lowest, _bottom_of(goal.lock_mark) - goal.door_position().y)
		_check(lowest > -0.01 and _bottom_of(goal.lock_mark) - goal.door_position().y < 0.05, "the lock lies on the ground and never goes into it (lowest %.3f m, key from side %d)" % [lowest, side])
	_check(_count("clank") == 2 and not goal.is_locked() and goal.lock_mark.visible, "he turns the key: it springs open and stays there (%d)" % _count("clank"))

## The height of the lowest painted point of a picture that stands in the world.
func _bottom_of(sprite: Sprite3D) -> float:
	var image := sprite.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var size := Vector2(image.get_size())
	var low := INF
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a > 0.5:
				var at := (Vector2(x, y) - size * 0.5) * sprite.pixel_size
				low = minf(low, (sprite.global_transform * Vector3(at.x + sprite.offset.x * sprite.pixel_size, -at.y + sprite.offset.y * sprite.pixel_size, 0.0)).y)
	return low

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

## The cat strolls and sits, runs from him to the far end of its way, and strolls again: never stuck.
func _cat(f: ShadowRunFeature) -> void:
	var cat: Cat = f.level.find_children("*", "Cat", true, false)[0]
	f.sensor.shielded = true
	var seen := {}
	var from := cat.position
	var t := _clock
	while _clock - t < 6.0:
		seen["walks" if cat.sprite.frame in range(Cat.WALK, Cat.BLINK) else "sits"] = true
		await get_tree().process_frame
	_check(seen.size() == 2 and cat.position.distance_to(from) > 0.8, "the cat sits and strolls (%.1f m)" % cat.position.distance_to(from))
	f.dracula.place_at(cat.global_position + cat.run.normalized() * 2.0, 0.0)
	await _until(func() -> bool: return cat._flees, 1.0)
	var runs := cat._flees
	await _until(func() -> bool: return not cat._flees, 5.0)
	var away := cat.global_position.distance_to(f.dracula.global_position)
	_check(runs and _count("paws") == 1 and away > cat.radius, "it runs from him (%.1f m away, heard %d times)" % [away, _count("paws")])
	from = cat.position
	await _until(func() -> bool: return cat.position.distance_to(from) > 0.5, 9.0)
	_check(cat.position.distance_to(from) > 0.5, "and strolls again")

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
