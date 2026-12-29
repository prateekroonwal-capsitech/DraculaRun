extends "res://game/scenes/test/RunOverCheck.gd"
## The bat flight (headless, in real time), in Chapel Crossing (level 7):
##   1. a bite brings him a bat: the Fly button appears, grey where he cannot land anywhere; no bat circles him;
##   2. at a wide strip of sun a ring shows where he would land, also when he grows bored; however hard he is pushed, he waits;
##   3. a tap on the button: he flies over, not singed, not seen, no checkpoint on the way; the bat and the button are gone.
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
	var button := f.hud.get_fly_button()
	_check(button.visible and not button.disabled and not him.flight.bats[0].visible, "it waits in the Fly button, not in the street")
	for v in f.villagers():
		v.set_active(false)
	f.sensor.set_active(true)
	for gap: Dictionary in (await _all_flights(f)).slice(0, 1):
		him.place_at(gap.from, 0.0)
		await _wait(0.4)
		await _push(f, gap.dir, 1.0, 1.5)
		_check(him.flight.is_ready and not _is_over(f, gap), "pushed at the sun: he waits")
		him.place_at(gap.from, atan2(-gap.dir.x, -gap.dir.y))
		await _wait(0.6)
		_check(him.flight.landing.visible and him.flight.spot.distance_to(gap.to) < 1.5, "a ring shows where he would land (%.1f m from it)" % him.flight.spot.distance_to(gap.to))
		_check(button.modulate == Color.WHITE, "the button is lit")
		var ring := him.flight.spot
		him._still = him.bored_after
		await _wait(1.5)
		_check(absf(angle_difference(him._heading, him._rest_heading)) > 0.3 and him.flight.landing.visible and him.flight.spot.distance_to(ring) < 0.3, "bored he turns to the camera: ring and button stay")
		him.place_at(gap.from, atan2(gap.dir.x, gap.dir.y))
		await _wait(0.6)
		if not him.flight.spot.is_finite():
			_check(button.modulate != Color.WHITE and not him.flight.landing.visible, "his back to the sun: no ring, a grey button")
			button.pressed.emit()
			_check(him.flight.is_ready and not him.is_hidden(), "a tap on the grey button costs him nothing")
		him.place_at(gap.from, atan2(-gap.dir.x, -gap.dir.y))
		await _wait(0.6)
		var seen := {"ring": 0.0, "hidden": false}
		f._checkpoint = {}
		button.pressed.emit()
		for i in 240:
			seen.ring = maxf(seen.ring, f.sensor.exposure)
			if him.is_hidden() and not seen.hidden:
				seen.hidden = guard._target_hidden and f.sensor.shielded
				f._on_sun_drag_started()
				f._on_sun_drag_ended()
			if i > 10 and not him.is_hidden():
				break
			await get_tree().process_frame
		_check(_is_over(f, gap) and f.level.grid.is_walkable(f.level.grid.cell_at(him.global_position)), "a tap on Fly: he flies over %.1f m" % gap.width)
		_check(seen.ring == 0.0, "not singed (%.0f %%)" % seen.ring)
		_check(seen.hidden and not guard._target_hidden and not f.sensor.shielded, "out of reach on the way, not after it")
		_check(f._checkpoint.is_empty(), "no checkpoint in mid-air")
		_check(him.collision_layer == 2 and f.has_flown(), "himself again")
		_check(not him.flight.is_ready and not button.visible and not him.flight.landing.visible, "the bat is used up, button and ring are gone")
		await _wait(0.6)
		_check(him.body_visual.mesh.visible and him.visual.position.length() < 0.05 and him.visual.scale.is_equal_approx(Vector3.ONE) and not him.flight.bats[0].visible, "he looks as before")
		him.place_at(gap.from, 0.0)
		await _wait(0.4)
		await _push(f, gap.dir, 1.0, 1.5)
		_check(not _is_over(f, gap), "without a bat he waits at the sun")
	print("BatFlightCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)

## Every flight there is in the level under this sun: where he stands, where the button takes him. None lands him in the sun.
func _all_flights(f: ShadowRunFeature) -> Array[Dictionary]:
	var grid := f.level.grid
	var out: Array[Dictionary] = []
	for i in range(0, grid.cell_count(), 3):
		@warning_ignore("integer_division")
		var c := Vector2i(i % grid.cols, i / grid.cols)
		for dir: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN] if grid.is_walkable(c) else []:
			f.dracula.place_at(grid.cell_center(c), atan2(-dir.x, -dir.y))
			var land := f._fly_spot()
			if land.is_finite():
				out.append({"from": grid.cell_center(c), "to": land, "dir": dir, "width": grid.cell_center(c).distance_to(land)})
	var sunny := 0
	for flight in out:
		f.dracula.place_at(flight.to, 0.0)
		await get_tree().physics_frame
		sunny += int(f.sensor.sample() > 0.0)
	_check(out.size() > 0 and sunny == 0, "%d flights in the level, %d of them end in the sun" % [out.size(), sunny])
	return out
