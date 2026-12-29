extends "res://game/scenes/test/RunOverCheck.gd"
## The bat flight (headless, in real time), in Chapel Crossing (level 7):
##   1. a bite brings him a bat; without one he cannot cross;
##   2. a small push at a wide strip of sun: he waits, the bat shows where he would land;
##   3. pushed all the way: he flies over, not singed, not seen, no checkpoint on the way; the bat is used up.
##   godot --headless --path . res://game/scenes/test/BatFlightCheck.tscn

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var f := await _open(registry.get_service(&"scene") as SceneManager, "Level02")
	var him := f.dracula
	var guard := f.villagers()[0]
	_check(f.level.level_number == f.flight_from_level, "the first level with bat flights (%d)" % f.level.level_number)
	f.sensor.set_active(false)
	for i in 60:
		if him.flight.is_ready:
			break
		if not him.is_busy():
			him.place_at(guard.global_position - guard.global_basis.z * 1.1, guard.rotation.y + PI)
		await get_tree().process_frame
	_check(him.flight.is_ready and guard.state == VillagerController.State.CHARMED, "a bite brings him a bat")
	await _wait(1.2)
	_check(him.flight.bats[0].visible and him.flight.bats[0].global_position.distance_to(him.global_position) < 2.8, "it circles him")
	for v in f.villagers():
		v.set_active(false)
	f.sensor.set_active(true)
	var gap := _find_strip(f, 2.5, 6.2, f.flight_reach)
	_check(not gap.is_empty(), "a gap of sun to fly over")
	if not gap.is_empty():
		him.place_at(gap.from, 0.0)
		await _wait(0.4)
		await _push(f, gap.dir, 0.4, 1.2)
		_check(him.flight.is_ready and not _is_over(f, gap), "a small push: he waits")
		him.place_at(gap.from, 0.0)
		await _wait(0.4)
		var seen := {"ring": 0.0, "ahead": INF, "hidden": false, "layer": 0}
		f._checkpoint = {}
		await _push(f, gap.dir, 1.0, 4.0, func() -> bool:
			seen.ring = maxf(seen.ring, f.sensor.exposure)
			if him.flight.is_ready:
				seen.ahead = minf(seen.ahead, him.flight.bats[0].global_position.distance_to(gap.to))
			elif him.is_hidden() and not seen.hidden:
				seen.hidden = guard._target_hidden and f.sensor.shielded
				f._on_sun_drag_started()
				f._on_sun_drag_ended()
			return not him.flight.is_ready and not him.is_hidden())
		_check(seen.ahead < 2.0, "the bat shows where he would land (%.1f m from it)" % seen.ahead)
		_check(_is_over(f, gap) and f.level.grid.is_walkable(f.level.grid.cell_at(him.global_position)), "pushed all the way: he flies over %.1f m" % gap.width)
		_check(seen.ring == 0.0, "not singed (%.0f %%)" % seen.ring)
		_check(seen.hidden and not guard._target_hidden and not f.sensor.shielded, "out of reach on the way, not after it")
		_check(f._checkpoint.is_empty(), "no checkpoint in mid-air")
		_check(him.collision_layer == 2 and f.has_flown(), "himself again")
		_check(not him.flight.is_ready, "the bat is used up")
		await _wait(0.6)
		_check(him.body_visual.mesh.visible and him.visual.position.length() < 0.05 and him.visual.scale.is_equal_approx(Vector3.ONE) and not him.flight.bats[0].visible, "he looks as before")
		him.place_at(gap.from, 0.0)
		await _wait(0.4)
		await _push(f, gap.dir, 1.0, 1.5)
		_check(not _is_over(f, gap), "without a bat he waits at the sun")
	print("BatFlightCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)
