extends "res://game/scenes/test/FeedbackCheck.gd"
## Help when stuck (headless, in real time):
##   1. the third lost try in a row offers "Show me the way"; lost again, "Skip this level"; the next level opens, no moon;
##   2. a player who does only what the arrow and the glove say gets through the level, and no sun turn burns him;
##      winning forgets the lost tries. The guards stand still: the help is about the sun.
##   godot --headless --path . res://game/scenes/test/HelpCheck.tscn -- --level=Intro01      (1 to 3 min per level)

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	var ui := registry.get_service(&"ui") as UIManager
	var save := registry.get_service(&"save") as SaveManager
	save.set_value(TermsPanel.ACCEPTED_KEY, true)   # else they would pause the map
	var level := "Intro01"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			level = arg.trim_prefix("--level=")
	var f := await _open(scene, level)
	var id := f._entry_id
	var next := f.catalog.get_entry_by_scene(f.catalog.get_next_scene(f.level.scene_file_path))
	for i in f.help_after_tries:
		var panel := await _lose(f, ui)
		_check(panel._help.visible == (i == f.help_after_tries - 1), "lost %d times: %s" % [i + 1, panel._help.text if panel._help.visible else "no offer"])
		if i < f.help_after_tries - 1:
			panel.retry_requested.emit()
		else:
			panel._help.pressed.emit()
		f = await _again(f, scene, level)
	_check(f._coach._help != null, "the way is shown")
	# Lost with the help on: skip.
	var sheet := await _lose(f, ui)
	_check(sheet._help.visible == (next != null) and (next == null or sheet._help.text.begins_with("Skip")), "lost with the help on: %s" % sheet._help.text)
	if next:
		sheet._help.pressed.emit()
		while scene.is_loading() or get_tree().current_scene is ShadowLevel:
			await get_tree().process_frame
		_check(LevelProgress.is_unlocked(save, f.catalog if is_instance_valid(f) else load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres"), 0) \
			and Array(save.get_value(LevelProgress.UNLOCKED_KEY, [])).has(next.id) and not LevelProgress.is_completed(save, id), "skipped: the next level is open, this one has no moon")
		_check(ShadowRunFeature._help_for == "", "the map ends the help")
	# Now the way itself.
	ShadowRunFeature._help_for = "res://game/scenes/gameplay/shadow_run/levels/%s.tscn" % level
	f = await _open(scene, level)
	var burn := await _follow(f)
	_check(f.state == ShadowRunFeature.LevelState.WON, "%s: the arrow and the glove lead to the crypt (%d spots)" % [level, f._coach._help.spots.size()])
	_check(burn.x < 20.0, "the sun turns burn him %.0f %% (the fullest ring on the way: %.0f %%)" % [burn.x, burn.y])
	_check(not Dictionary(save.get_value(LevelProgress.TRIES_KEY, {})).has(id), "won: the lost tries are forgotten")
	print("HelpCheck %s: %s" % [level, "PASS" if _bad == 0 else "FAIL (%d)" % _bad])
	get_tree().quit(1 if _bad > 0 else 0)

func _lose(f: ShadowRunFeature, ui: UIManager) -> GameOverPanel:
	f.force_death()
	while not ui.current() is GameOverPanel:
		await get_tree().process_frame
	if _film:
		await _wait(1.0)
	return ui.current() as GameOverPanel

## The same level, loaded again.
func _again(old: ShadowRunFeature, scene: SceneManager, level: String) -> ShadowRunFeature:
	while is_instance_valid(old):
		await get_tree().process_frame
	while true:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if cs is ShadowLevel and cs.name == level else null
		if f and f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING and not scene.is_loading():
			return f
	return null

## Does what the coach shows and nothing else. Returns how much the sun turns burned him, and the fullest ring on the whole way.
func _follow(f: ShadowRunFeature) -> Vector2:
	var coach := f._coach
	var js := f.hud.get_joystick()
	var view := f.hud.get_play_view_rect()
	var grid := f.level.grid
	for v in f.villagers():
		v.set_active(false)
	var walked := 0.0
	var turned := 0.0
	var was := 0.0
	var step := -1
	var since := 0.0
	while f.state == ShadowRunFeature.LevelState.PLAYING and since < 60.0:
		await get_tree().physics_frame
		since += get_physics_process_delta_time()
		walked = maxf(walked, f.sensor.exposure)
		# Burned while he stands and turns the sun: the help's fault. (Walking he takes the shortest way, along the very edge of the shade.)
		if coach.help_sun != Vector2.INF and not f.dracula.is_moving():
			turned += maxf(0.0, f.sensor.exposure - was)
		was = f.sensor.exposure
		if coach.help_step != step:
			step = coach.help_step
			since = 0.0
		if coach.help_sun != Vector2.INF:
			if not js.is_dragging():
				js.press_at(view.position + view.size * Vector2(0.75, 0.7))
			js.move_to(js.steer_toward(coach.help_sun.x, coach.help_sun.y))
		elif js.is_dragging():
			js.release()
		elif coach._help_says == "help_hide":
			if f.hidden_spot() == null and not f.dracula.is_moving():
				f.go_hide(f.near_hide_spot())
		elif coach._target() and not f.dracula.is_moving() and f.sun_rig.is_settled() and not grid.is_busy() and coach._help_says != "help_wait":
			f.move_to(coach._target().global_position)
	if f.state != ShadowRunFeature.LevelState.WON:
		print("  stuck at spot %d of %d, he is at %s, spot %s, says %s, sun %.1f/%.1f, wants %s, ring %.0f" % [step + 1, coach._help.spots.size(), f.dracula.global_position,
			coach._help.spots[step], coach._help_says, f.sun_rig.azimuth, f.sun_rig.elevation, coach.help_sun, f.sensor.exposure])
	return Vector2(turned, walked)
