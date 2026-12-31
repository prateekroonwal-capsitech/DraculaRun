extends Node

## End-to-end test for the Shadow Run puzzle levels. Boots GameService (like Boot.tscn),
## loads Level01 through SceneManager and then:
##   1. Level 1: pause/resume, an unreachable move (no move),
##      and the sun exposure guard (dragging toward an exposing angle must stop short
##      and Dracula must take no exposure).
##   2. Plays all levels TWICE — joystick mode, then slider mode (the mode is set through
##      SaveManager and must be picked up at level start) — replaying LevelSolver's plan
##      (moves through move_to(); the move stick is covered by MoveStickCheck); sun adjustments are joystick grabs steered through
##      the plan's waypoints (rate control, like a thumb) or slider drags to the mapped
##      finger position. After every step Dracula and the goal must not
##      sit under the active sun control. Each goal → Level Complete → Next.
##      Level 1 also checks the Settings switch (from Pause) (instant swap + saved setting).
##      Run with `--resolution 1080x2400` / `1440x1920` to check other aspect ratios.
##   3. Death → Retry `retries` times on Level01, checking node count / GameBus connections.
## Also checks the saved progression. Exit code 0 = everything passed.
##   godot --headless --path . res://game/scenes/test/ShadowRunSoakTest.tscn   (about 40 min; not with --fixed-fps: frames outrun the loading)
## `-- --level=3` plays only the third of these levels: start several side by side.
## Test harness only: it is allowed to use ServiceRegistry.

const FIRST_LEVEL := "res://game/scenes/gameplay/shadow_run/levels/Level01.tscn"
const SOLVER := preload("res://game/scenes/gameplay/shadow_run/level/level_solver.tres")

@export var retries: int = 5
@export var level_count: int = 10
@export var node_tolerance: int = 4
@export var step_timeout: float = 25.0

var _registry: Node
var _logger: Node
var _failures: int = 0

func _ready() -> void:
	# The current scene is freed by every SceneManager.go_to(); run the driver from a
	# root-level node instead.
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "SoakDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _fail(msg: String) -> void:
	_failures += 1
	_logger.error("Soak: " + msg)

func _run() -> void:
	_registry = get_tree().root.get_node_or_null("ServiceRegistry")
	if not _registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	_logger = _registry.get_service(&"logger") as Node
	var scene := _registry.get_service(&"scene") as SceneManager
	var ui := _registry.get_service(&"ui") as UIManager
	var bus: Node = _registry.get_service(&"bus")
	var save := _registry.get_service(&"save") as SaveManager
	save.set_value(TermsPanel.ACCEPTED_KEY, true)   # else they would pause the map
	Engine.time_scale = 3.0
	_logger.info("Soak: saved sun control mode from the previous run: %s" % str(save.get_value(SunInput.SUN_MODE_KEY, "(none)")))

	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	var first := catalog.get_index_by_scene(FIRST_LEVEL)   # the intro levels before it are not played here
	var only := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			only = a.trim_prefix("--level=").to_int()
	var played: Array = [only - 1] if only else range(level_count)
	if only > 1:
		retries = 0   # the part with the first level does those
	var prev_id := 0
	for mode: SunInput.Mode in [SunInput.Mode.JOYSTICK, SunInput.Mode.SLIDER]:
		save.set_value(SunInput.SUN_MODE_KEY, SunInput.MODE_KEYS[mode])
		scene.go_to(catalog.get_entry(first + played[0]).scene_path)
		for li: int in played:
			var feature := await _wait_for_feature(prev_id)
			if feature == null:
				_fail("level %d never started" % (li + 1))
				break
			prev_id = feature.get_instance_id()
			if feature.get_sun_mode() != mode or not feature.hud.active_sun_input().is_visible_in_tree():
				_fail("level %d did not start in the saved %s mode" % [li + 1, SunInput.MODE_KEYS[mode]])
			if li == 0 and mode == SunInput.Mode.JOYSTICK:
				_logger.info("Soak: viewport %s" % str(get_viewport().get_visible_rect().size))
				for c in feature.find_children("*", "TutorialCoach", true, false):
					c.free()   # it switches the guard off at each of its steps but the lesson's
				feature.sun_guard_enabled = true   # the guard checks below need it on
				await _check_basics(feature, ui)
				await _check_mode_switch(feature, ui, save)
				await _check_joystick(feature)
				feature.sun_guard_enabled = false
			await _play_level(feature)
			var panel := await _wait_for_panel(ui, "LevelCompletePanel") as LevelCompletePanel
			if panel == null:
				_fail("Level Complete panel did not open on level %d" % (li + 1))
				break
			_logger.info("Soak: level %d complete (%s mode)" % [li + 1, SunInput.MODE_KEYS[mode]])
			await _check_halted(feature)
			if only:
				panel.home_requested.emit()
				break
			if li == level_count - 1:   # "Next level" would lead on to the Sunrise Run: SunriseCheck plays it
				panel.home_requested.emit()
				break
			panel.next_requested.emit()
		# Wait for the map.
		while scene.is_loading() or not (get_tree().current_scene is HomeScene):
			await get_tree().process_frame
	for li: int in played:
		if not LevelProgress.is_completed(save, catalog.get_entry(first + li).id):
			_fail("progression not saved for level %d" % (first + li + 1))
	# Leave the player's setting at the default.
	save.set_value(SunInput.SUN_MODE_KEY, SunInput.MODE_KEYS[SunInput.Mode.JOYSTICK])
	save.save_game()
	# Death → Retry stability.
	scene.go_to(FIRST_LEVEL)
	var counts: PackedInt32Array = []
	for i in retries:
		var feature := await _wait_for_feature(prev_id)
		if feature == null:
			_fail("retry %d: level never started" % i)
			break
		prev_id = feature.get_instance_id()
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		if i == 1:
			await _check_checkpoint_restored(feature)
		if i == 0:
			await _check_free_sun(feature)   # the first death is a real burn with the guard off
		else:
			feature.force_death()
		var panel := await _wait_for_panel(ui, "GameOverPanel") as GameOverPanel
		if panel == null:
			_fail("Game Over panel never opened")
			break
		if i == 0:
			# Back to last sun turn: the burn above started with a sun turn from the start spot.
			if not feature.has_checkpoint() or not panel.get_node("%CheckpointButton").visible:
				_fail("checkpoint: no 'Back to last sun turn' after a sun-turn death")
			panel.checkpoint_requested.emit()
		else:
			panel.retry_requested.emit()
	# Let the last Retry finish loading so quitting never interrupts a scene load.
	await _wait_for_feature(prev_id)
	if counts.size() >= 2 and absi(counts[counts.size() - 1] - counts[0]) > node_tolerance:
		_fail("node count drifted %s" % str(counts))
	if bus.game_started.get_connections().size() > 1:
		_fail("leaked GameBus.game_started connections")
	Engine.time_scale = 1.0
	if _failures == 0:
		_logger.info("Soak: PASS (levels played: %d, retry node counts %s)" % [level_count, str(counts)])
	else:
		_logger.error("Soak: FAIL (%d problem(s))" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

# ── Level 1 basics ────────────────────────────────────────────────────────

func _check_basics(f: ShadowRunFeature, ui: UIManager) -> void:
	# Pause / resume.
	f.request_pause()
	await get_tree().process_frame
	if not (ui.current() is PausePanel) or not get_tree().paused:
		_fail("pause panel did not open / tree not paused")
	else:
		(ui.current() as PausePanel)._on_resume_pressed()
		await get_tree().process_frame
	# Unreachable move: the goal is in sun at the start angle → no move.
	f.move_to(f.level.goal.global_position)
	await _wait_still(f)
	if f.dracula.global_position.distance_to(f.level.start.global_position) > 0.6:
		_fail("unreachable move moved Dracula")
	var grid := f.level.grid
	var target := grid.nearest_walkable(grid.cell_at(f.dracula.global_position + Vector3(0.6, 0, -2.0)), 3)
	f.move_to(grid.cell_center(target))
	await _wait_still(f)
	if f.dracula.global_position.distance_to(grid.cell_center(target)) > 0.35:
		_fail("move to a walkable cell did not move Dracula there")
	await _check_turning(f, target)
	# Exposure guard: drag toward the far end; the sun must stop short, no exposure.
	var blocked := [false]
	var cb := func() -> void: blocked[0] = true
	var turns0 := f.sun_turns()
	f.sun_rig.guard_blocked.connect(cb)
	f._on_sun_drag_started()
	f.sun_rig.set_target(f.level.azimuth_min, f.sun_rig.target_elevation)
	await _wait_settled(f)
	f._on_sun_drag_ended()
	f.sun_rig.guard_blocked.disconnect(cb)
	if not blocked[0] or f.sun_rig.azimuth <= f.level.azimuth_min + 0.5:
		_fail("guard did not stop the sun (az %.1f)" % f.sun_rig.azimuth)
	if f.sensor.exposure > 0.5:
		_fail("Dracula took exposure while the guard was active (%.1f)" % f.sensor.exposure)
	_logger.info("Soak: guard stopped the sun at az %.1f, exposure %.1f" % [f.sun_rig.azimuth, f.sensor.exposure])
	# Back to the level's start angle (moving back toward safety is allowed).
	f._on_sun_drag_started()
	f.sun_rig.set_target(f.level.sun_start_azimuth, f.level.sun_start_elevation)
	await _wait_settled(f)
	f._on_sun_drag_ended()
	await _wait_still(f)
	# Sun turns: the two drags above count, a 1° nudge doesn't.
	var turns := f.sun_turns()
	f._on_sun_drag_started()
	f.sun_rig.set_target(f.sun_rig.target_azimuth + 1.0, f.sun_rig.target_elevation)
	await _wait_settled(f)
	f._on_sun_drag_ended()
	if turns - turns0 != 2 or f.sun_turns() != turns:
		_fail("sun turns: expected +2 after two drags and +0 for a 1° nudge, got +%d then +%d" % [turns - turns0, f.sun_turns() - turns])

# ── Turning and animation ─────────────────────────────────────────────────

## A target behind Dracula: he turns (almost) in place first and only sets off once he
## faces the path; Locomotion is past the Walk point while running and back to Idle (0)
## after arriving. Ends back on `home`.
func _check_turning(f: ShadowRunFeature, home: Vector2i) -> void:
	var grid := f.level.grid
	var d := f.dracula
	var tree := d.body_visual.animation_tree
	var region := grid.region_from(grid.cell_at(d.global_position))
	# Walkable cell 2–4 m behind him (toward +Z) in his region.
	var behind := Vector2i(-1, -1)
	for dist in [8, 7, 9, 6, 10, 5]:
		for dx in [0, 1, -1, 2, -2]:
			var c := grid.cell_at(d.global_position) + Vector2i(dx, -dist)
			if grid.in_bounds(c) and region[grid.index_of(c)] != 0 and grid.lit_neighbours(c) == 0:
				behind = c
				break
		if behind.x >= 0:
			break
	if behind.x < 0:
		_logger.info("Soak: turning check skipped (no shade behind Dracula)")
		return
	var start_pos := d.global_position
	f.move_to(grid.cell_center(behind))
	var set_off_err := -1.0
	var peak_blend := 0.0
	for _i in 240:
		await get_tree().physics_frame
		peak_blend = maxf(peak_blend, float(tree.get(&"parameters/Locomotion/blend_position")))
		if set_off_err < 0.0 and d.global_position.distance_to(start_pos) > 0.05:
			var to := grid.cell_center(behind) - start_pos
			set_off_err = rad_to_deg(absf(angle_difference(d.visual.rotation.y, atan2(-to.x, -to.z))))
		if not d.is_moving() and set_off_err >= 0.0:
			break
	await _wait_still(f)
	await _physics_frames(60)   # the Idle blend eases out over ~1 s; 20 frames only passed while region refreshes stalled the game
	if set_off_err < 0.0 or set_off_err > d.turn_in_place_release + 25.0:
		_fail("turning: set off %.0f° away from the path (should turn first)" % set_off_err)
	if peak_blend < d.body_visual.walk_clip_speed:
		_fail("turning: Locomotion never reached Walk/Run while moving (peak %.2f)" % peak_blend)
	if float(tree.get(&"parameters/Locomotion/blend_position")) > 0.05:
		_fail("turning: not back to Idle after arriving")
	_logger.info("Soak: turning OK — turned to %.0f° off the path before setting off, Locomotion peak %.2f, Idle after" % [set_off_err, peak_blend])
	f.move_to(grid.cell_center(home))
	await _wait_still(f)

func _physics_frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame

## Behind the Level Complete panel nothing moves or can hurt him: Dracula stands still
## (no path, no speed), input is off, exposure and villagers are switched off.
func _check_halted(f: ShadowRunFeature) -> void:
	var pos := f.dracula.global_position
	await _physics_frames(45)
	var drift := f.dracula.global_position.distance_to(pos)
	var problems: Array[String] = []
	if drift > 0.01:
		problems.append("he moved %.2f m" % drift)
	if f.dracula.is_moving() or f.dracula.get_cur_speed() > 0.0 or f.dracula.is_dead_or_dying():
		problems.append("moving=%s speed=%.2f dying=%s" % [str(f.dracula.is_moving()), f.dracula.get_cur_speed(), str(f.dracula.is_dead_or_dying())])
	if f.sensor.is_physics_processing() or f.sensor.exposure > 0.0:
		problems.append("exposure still running (%.1f)" % f.sensor.exposure)
	for v in f.villagers():
		if v.is_physics_processing():
			problems.append("villager %s still active" % v.name)
	if f.is_running() or f.hud.active_sun_input().is_dragging():
		problems.append("input still live")
	if problems.is_empty():
		_logger.info("Soak: level %d won: Dracula halted, exposure/villagers/input off" % f.level.level_number)
	else:
		_fail("level %d won but %s" % [f.level.level_number, ", ".join(problems)])

## Guard off (the default): the sun turns freely, Dracula burns in sunlight.
func _check_free_sun(f: ShadowRunFeature) -> void:
	var start_exposure := f.sensor.exposure
	f._on_sun_drag_started()   # a sun turn: takes the checkpoint the next retry goes back to
	f.sun_rig.set_target(f.level.azimuth_min, f.sun_rig.target_elevation)
	await _wait_settled(f)
	f._on_sun_drag_ended()
	if absf(f.sun_rig.azimuth - f.level.azimuth_min) > 0.5:
		_fail("free sun: the sun stopped at %.1f instead of %.1f" % [f.sun_rig.azimuth, f.level.azimuth_min])
	var t := 0.0
	while not f.dracula.is_dead_or_dying() and t < 3.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_logger.info("Soak: free sun reached az %.1f; exposure %.1f → %.1f, burning=%s after %.1f s" % [
		f.sun_rig.azimuth, start_exposure, f.sensor.exposure, str(f.dracula.is_dead_or_dying()), t])
	if not f.dracula.is_dead_or_dying():
		_fail("free sun: Dracula did not burn in sunlight")

## After "Back to last sun turn": Dracula at the turn's start spot, sun at its start angle,
## alive and unexposed, the turn that went wrong counted.
func _check_checkpoint_restored(f: ShadowRunFeature) -> void:
	await _physics_frames(30)
	var d := f.dracula.global_position.distance_to(f.level.start.global_position)
	if d > 0.6 or absf(f.sun_rig.azimuth - f.level.sun_start_azimuth) > 0.5 or f.sun_turns() != 1 			or f.dracula.is_dead_or_dying() or f.sensor.exposure > 0.5:
		_fail("checkpoint: not restored (%.2f m from the turn spot, sun az %.1f, turns %d, exposure %.1f)" % [
			d, f.sun_rig.azimuth, f.sun_turns(), f.sensor.exposure])
	else:
		_logger.info("Soak: checkpoint restored (%.2f m from the turn spot, turns %d)" % [d, f.sun_turns()])

# ── Playthrough ───────────────────────────────────────────────────────────

func _play_level(f: ShadowRunFeature) -> void:
	# A shut gate is a wall on the live grid, but the solver opens gates itself: lift them meanwhile.
	var gates := f.level.find_children("*", "SunGate", true, false)
	for gate: SunGate in gates:
		f.level.grid.set_blocked(gate.cells(f.level.grid), false)
	var r := SOLVER.solve_schedule(f.level) if f.level.auto_sun else SOLVER.solve(f.level)
	for gate: SunGate in gates:
		f.level.grid.set_blocked(gate.cells(f.level.grid), not gate.is_open)
	if not r.solvable:
		_fail("level %d unsolvable in game: %s" % [f.level.level_number, r.error])
		return
	var plan: Array = r.plan
	var turns_before := f.sun_turns()
	# Villagers are covered by VillagerStealthTest; here they stand still so the solver's
	# shade plan can be replayed. Hide steps still go through a real tap on the spot.
	for v in f.villagers():
		v.set_active(false)
	for key in f._keys:   # the plan goes straight to the crypt; the lock itself is KeyCheck's job
		key.body_entered.emit(f.dracula)
	var peak := 0.0
	var taps := 0
	var i := 0
	await _check_overlap(f)
	while i < plan.size():
		var step: Dictionary = plan[i]
		if step.type == "move":
			var cell: Vector2i = step.cell
			var dest := f.level.grid.cell_center(cell)
			var spot := f.level.get_node_or_null(step.hide) as HideSpot if step.has("hide") else null
			if spot:
				var spot_screen := get_viewport().get_camera_3d().unproject_position(spot.global_position + Vector3(0.0, 0.8, 0.0))
				if f.hud.is_in_play_view(spot_screen) and f.pick_hide_spot(spot_screen) == spot:
					f.handle_tap(spot_screen)
					taps += 1
				else:
					f.go_hide(spot)
			else:
				f.move_to(dest)
			peak = maxf(peak, await _wait_still(f))
			if f._finished:
				break
			if f.dracula.global_position.distance_to(dest) > 0.35:
				var g := f.level.grid
				var from := g.nearest_walkable(g.cell_at(f.dracula.global_position), 1)
				_fail("level %d: could not walk to %s (stuck at %s, cell %s / own cell %s shaded=%s; sun %.1f/%.1f settled=%s; grid busy=%s; exposure %.1f; target walkable=%s; path=%s)" % [
					f.level.level_number, str(cell), str(f.dracula.global_position), str(from),
					str(g.cell_at(f.dracula.global_position)), str(g.is_shaded(g.cell_at(f.dracula.global_position))),
					f.sun_rig.azimuth, f.sun_rig.elevation, str(f.sun_rig.is_settled()), str(g.is_busy()), f.sensor.exposure,
					str(g.is_walkable(cell)), str(not g.find_path(from, cell).is_empty())])
				return
			if spot:
				await _physics_frames(20)
				if f.hidden_spot() != spot:
					_fail("level %d: did not hide in %s" % [f.level.level_number, str(step.hide)])
					return
			i += 1
		elif f.level.auto_sun:
			# The sun runs by itself: wait (in place) until it holds at the plan's next key.
			if not f.hud._lock.is_visible_in_tree() or f.hud.get_strip().is_visible_in_tree() or f.hud.get_joystick()._knob.visible:
				_fail("level %d: the sun runs by itself, but his sun control is on the screen, or the seal is not" % f.level.level_number)
			var key: int = plan[i].key
			var t := 0.0
			while t < 60.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var st := f.auto_sun_state()
				if st.key == key and not st.moving and f.sun_rig.is_settled() and not f.level.grid.is_busy():
					break
			if f.dracula.is_dead_or_dying():
				_fail("level %d: burned while the sun swept to key %d" % [f.level.level_number, key])
				return
			i += 1
		else:
			# One adjustment = one joystick grab through all consecutive sun waypoints.
			var waypoints: Array[Vector2] = []
			while i < plan.size() and plan[i].type == "sun":
				waypoints.append(Vector2(plan[i].azimuth, plan[i].elevation))
				i += 1
			var ok: bool = await _joystick_sun(f, waypoints) if f.get_sun_mode() == SunInput.Mode.JOYSTICK \
				else await _slider_sun(f, waypoints)
			if not ok:
				return
			await _wait_still(f)
		await _check_overlap(f)
	_logger.info("Soak: level %d played with the %s (%d plan steps, %d hide taps, peak exposure %.1f, %d sun turns)" % [
		f.level.level_number, SunInput.MODE_KEYS[f.get_sun_mode()], plan.size(), taps, peak, f.sun_turns() - turns_before])
	# A turn counts each time the sun comes to rest, and the replay rests at every waypoint of the plan,
	# also within one grab (at most: a step can be under 4°).
	var expected: int = 0 if f.level.auto_sun else plan.filter(func(p: Dictionary) -> bool: return p.type == "sun").size()
	if f.sun_turns() - turns_before > expected:
		_fail("level %d: %d sun turns counted for %d sun steps" % [f.level.level_number, f.sun_turns() - turns_before, expected])

## One stick grab per adjustment: thumb down on the sun half, then steer toward each
## waypoint (the stick turns the sun while held, faster the further it is pushed).
func _joystick_sun(f: ShadowRunFeature, waypoints: Array[Vector2]) -> bool:
	var js := f.hud.get_joystick()
	var view := f.hud.get_play_view_rect()
	js.press_at(Vector2(view.position.x + view.size.x * 0.75, view.position.y + view.size.y * 0.7))
	if not js.is_dragging():
		_fail("sun stick grab failed")
		return false
	for w in waypoints:
		var t := 0.0
		while (absf(f.sun_rig.target_azimuth - w.x) > 0.3 or absf(f.sun_rig.target_elevation - w.y) > 0.3) and t < step_timeout:
			js.move_to(js.steer_toward(w.x, w.y))
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		f.sun_rig.set_target(w.x, w.y)   # the last fraction of a degree: steering eases in, never quite lands
		await _wait_settled(f)
		if absf(f.sun_rig.azimuth - w.x) > 0.6 or absf(f.sun_rig.elevation - w.y) > 0.6:
			js.release()
			_fail("level %d: stick could not bring the sun to %.1f/%.1f (at %.1f/%.1f)" % [
				f.level.level_number, w.x, w.y, f.sun_rig.azimuth, f.sun_rig.elevation])
			return false
	js.release()
	await _wait_settled(f)
	return true

## Slider mode: one strip drag per waypoint, finger placed where the strip maps to it.
func _slider_sun(f: ShadowRunFeature, waypoints: Array[Vector2]) -> bool:
	# One press per adjustment (one sun turn), sliding through every waypoint before release.
	var strip := f.hud.get_strip()
	var c := strip.get_global_rect().get_center()
	var from := Vector2(f.sun_rig.target_azimuth, f.sun_rig.target_elevation)
	strip.press_at(c)
	if not strip.is_dragging():
		_fail("slider grab failed")
		return false
	for wi in waypoints.size():
		var w := waypoints[wi]
		strip.move_to(strip.finger_for(c, from.x, from.y, w.x, w.y))
		await _wait_settled(f)
		if wi == waypoints.size() - 1:
			strip.release()
			await _wait_settled(f)
		if absf(f.sun_rig.azimuth - w.x) > 1.0 or absf(f.sun_rig.elevation - w.y) > 1.0:
			_fail("level %d: slider could not bring the sun to %.1f/%.1f (at %.1f/%.1f)" % [
				f.level.level_number, w.x, w.y, f.sun_rig.azimuth, f.sun_rig.elevation])
			if strip.is_dragging():
				strip.release()
			return false
	return true

## Pause panel switch: swaps the visible control instantly and saves the choice.
func _check_mode_switch(f: ShadowRunFeature, ui: UIManager, save: SaveManager) -> void:
	f.request_pause()
	await get_tree().process_frame
	var panel := ui.current() as PausePanel
	if panel == null:
		_fail("mode switch: pause panel did not open")
		return
	panel.settings_requested.emit()
	var settings := ui.current() as SettingsPanel
	if settings == null:
		_fail("mode switch: settings did not open")
		return
	settings.sun_control.button_pressed = true
	await get_tree().process_frame
	if f.get_sun_mode() != SunInput.Mode.SLIDER or not f.hud.get_strip().is_visible_in_tree() or f.hud.get_joystick().is_visible_in_tree():
		_fail("mode switch: slider did not replace the joystick")
	if str(save.get_value(SunInput.SUN_MODE_KEY, "")) != "slider":
		_fail("mode switch: choice not saved")
	settings.sun_control.button_pressed = false
	await get_tree().process_frame
	if f.get_sun_mode() != SunInput.Mode.JOYSTICK or not f.hud.get_joystick().is_visible_in_tree() or f.hud.get_strip().is_visible_in_tree():
		_fail("mode switch: joystick did not come back")
	settings.close()
	panel._on_resume_pressed()
	await _physics_frames(30)   # camera re-frames for the joystick play view
	_logger.info("Soak: settings sun control switch OK (saved as '%s')" % str(save.get_value(SunInput.SUN_MODE_KEY, "")))

## Dracula and the goal must never sit under the active sun control while they are on screen
## (his next spot may: he walks by the stick, nobody touches the spot). Waits for the camera to settle.
func _check_overlap(f: ShadowRunFeature) -> void:
	if f.get_sun_mode() == SunInput.Mode.JOYSTICK or f.hud.is_sun_locked():
		return   # the stick floats wherever the thumb lands: nothing is ever fixed over the view
	await _physics_frames(25)
	var js := f.hud.active_sun_input()
	var cam := get_viewport().get_camera_3d()
	var view := get_viewport().get_visible_rect()
	if view.size.x >= view.size.y:
		return   # headless gives a square view, no phone has one: judged in a window (--resolution 540x1170)
	var points := {"Dracula": f.dracula.global_position, "goal": f.level.goal.global_position}
	for key in points:
		var wp: Vector3 = points[key]
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		if view.has_point(sp) and js.contains(sp):
			_fail("level %d: %s is under the sun %s (screen %s, viewport %s)" % [
				f.level.level_number, key, SunInput.MODE_KEYS[f.get_sun_mode()], str(sp.round()), str(view.size)])

## Sun stick (joystick mode) on level 1: it shows where the thumb lands on the right half,
## the left half stays play view, holding it right turns the sun and letting go stops it,
## up raises the sun, keys move it, and the guard stops it with a red flash. Ends back on the
## level's start angle.
func _check_joystick(f: ShadowRunFeature) -> void:
	var js := f.hud.get_joystick()
	var sun := f.sun_rig
	var view := f.hud.get_play_view_rect()
	var thumb := Vector2(view.position.x + view.size.x * 0.75, view.position.y + view.size.y * 0.7)
	if f.hud.is_in_play_view(thumb) or not f.hud.is_in_play_view(Vector2(view.position.x + view.size.x * 0.25, thumb.y)):
		_fail("stick: the right half must be the sun's and the left half the play view's")
	var before := f.dracula.global_position
	var start := Vector2(sun.azimuth, sun.elevation)
	js.press_at(thumb)
	if not js.is_dragging() or not js._ring.visible:
		_fail("stick: no stick where the thumb landed")
	js.move_to(thumb - Vector2(js.radius, 0.0))   # a slide to the left: shadows left, so the sun goes right
	await _physics_frames(20)
	js.release()
	await _wait_settled(f)
	var turned := sun.azimuth - start.x
	if turned < 3.0:
		_fail("stick: a slide to the left did not turn the sun right (%.1f°)" % turned)
	var held := sun.azimuth
	await _physics_frames(20)
	if absf(sun.azimuth - held) > 0.2:
		_fail("stick: the sun kept turning after letting go")
	if f.dracula.global_position.distance_to(before) > 0.05:
		_fail("stick: using the sun moved Dracula")
	js.press_at(thumb)
	js.move_to(thumb + Vector2(0.0, -js.radius))   # push up: the sun climbs
	await _physics_frames(20)
	js.release()
	await _wait_settled(f)
	if sun.elevation <= start.y + 1.0 and sun.elevation < sun.elevation_max - 0.5:
		_fail("stick: pushing up did not raise the sun (%.1f)" % sun.elevation)
	# Keys move the sun.
	var az_before := sun.azimuth
	var key := InputEventKey.new()   # E = shadows right (the sun goes left), as a real key press
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await _physics_frames(4)
	var key_up := key.duplicate() as InputEventKey
	key_up.pressed = false
	Input.parse_input_event(key_up)
	await _wait_settled(f)
	if sun.azimuth >= az_before - 0.5:
		_fail("stick: E key did not move the sun left (az %.1f)" % sun.azimuth)
	# Guard: steer hard toward the minimum azimuth; the sun stops short, the stick flashes red.
	var blocked := [false]
	var cb := func() -> void: blocked[0] = true
	sun.guard_blocked.connect(cb)
	js.press_at(thumb)
	var flash := 0.0
	for k in 240:
		js.move_to(thumb + Vector2(js.radius, 0.0))
		await get_tree().physics_frame
		flash = maxf(flash, 1.0 - js._ring.self_modulate.g)
		if blocked[0] and k > 30:
			break
	js.release()
	sun.guard_blocked.disconnect(cb)
	if not blocked[0] or sun.azimuth <= sun.azimuth_min + 0.5:
		_fail("stick: guard did not stop the sun (az %.1f)" % sun.azimuth)
	if flash < 0.2:
		_fail("stick: no red flash when the guard stopped the sun")
	if f.sensor.exposure > 0.5:
		_fail("stick: Dracula took exposure while the guard was active (%.1f)" % f.sensor.exposure)
	_logger.info("Soak: sun stick OK — turned %.1f°, guard stopped the sun at az %.1f (flash %.2f)" % [turned, sun.azimuth, flash])
	# Back to the level's start angle through the stick (moving back toward safety is allowed).
	await _joystick_sun(f, [Vector2(f.level.sun_start_azimuth, f.level.sun_start_elevation)] as Array[Vector2])
	await _wait_still(f)

## Waits until Dracula stops moving; returns the peak exposure seen meanwhile.
func _wait_still(f: ShadowRunFeature) -> float:
	var peak := 0.0
	var t := 0.0
	await get_tree().physics_frame
	while not f.is_idle() and t < step_timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		peak = maxf(peak, f.sensor.exposure)
	return peak

func _wait_settled(f: ShadowRunFeature) -> void:
	var t := 0.0
	await get_tree().physics_frame
	while not f.sun_rig.is_settled() and t < step_timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

func _wait_for_panel(ui: UIManager, cls: String) -> Control:
	var t := 0.0
	while t < step_timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
		var c := ui.current()
		if c and c.get_class() != "" and c.get_script() and (c.get_script() as Script).get_global_name() == cls:
			return c
	return null

## Waits for a NEW, running ShadowRunFeature (not the one from the scene being replaced).
func _wait_for_feature(previous_id: int) -> ShadowRunFeature:
	for _i in 900:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs and cs is ShadowLevel:
			var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
			if f and f.is_story_card_open():
				f.close_story_card()
			if f and f.get_instance_id() != previous_id and f.is_running():
				return f
	return null
