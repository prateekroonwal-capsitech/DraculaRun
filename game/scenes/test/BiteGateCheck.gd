extends SceneTree
## Bite and sun gate check on the test level (levels/LevelLab.tscn), in the real game.
## godot --headless --path . --script res://game/scenes/test/BiteGateCheck.gd [-- --shots=<dir>]   (exit 0 = pass; shots need a display)

var _bad := 0
var _shots := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout

func _shot(file: String) -> void:
	if _shots == "":
		return
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(_shots + "/" + file + ".png")

func _shot_behind(f: Node, v: Node3D, file: String) -> void:
	if _shots == "":
		return
	f._bite_fill = 0.5
	for i in 6:
		_stand(f, v, 1.3)
		await process_frame
	root.get_texture().get_image().save_png(_shots + "/" + file + ".png")

## Stand Dracula `dist` metres behind (or in front of) a villager.
func _stand(f: Node, v: Node3D, dist: float) -> void:
	var fwd := v.global_basis.z
	f.dracula.place_at(v.global_position - fwd * dist, v.rotation.y + PI)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
	var services: Node = load("res://game/autoloads/GameService.gd").new()
	services.name = "GameService"
	root.add_child(services)
	var level: Node = load("res://game/scenes/gameplay/shadow_run/levels/LevelLab.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	var f := level.get_node("Game/ShadowRunFeature")
	for i in 3000:
		await physics_frame
		f._save = null   # never touch the player's progress
		if f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.state == 2:   # PLAYING
			break
	_check(f.state == 2, "level plays")
	var gate: SunGate = level.get_node("SunGate1")
	var grid: ShadeGrid = level.grid
	var cell := grid.cell_at(gate.global_position)
	var v: VillagerController = f.villagers()[0]
	_check(not gate.is_open and grid.is_solid(cell), "gate starts shut and blocks the way")
	await _shot("1_start")
	f.sensor.set_active(false)
	f.sun_rig.set_target(55.0, 42.0)
	await _wait(2.5)
	_check(gate.is_open and not grid.is_solid(cell), "sunlight on the crystal opens it")
	f.dracula.place_at(Vector3(1, 0, -16), 0.0)
	await _wait(1.5)
	await _shot("2_gate_open")
	# Bite: front refused, sunlit refused, behind in shade works.
	v.set_active(true)
	_stand(f, v, -1.2)
	_check(not v.can_be_bitten(), "no bite from the front")
	_stand(f, v, 1.3)
	f.sensor.exposure_fraction = 1.0
	_check(not v.can_be_bitten(), "no bite in sunlight")
	f.sensor.exposure_fraction = 0.0
	_check(v.can_be_bitten(), "bite from behind in shade")
	var fill_at := 0.0
	for k in 20:   # 0.33 s behind him: filling, no bite yet (bite_fill_time 0.6 s)
		_stand(f, v, 1.3)
		await physics_frame
	fill_at = f._bite_fill
	_check(v.bite_mark.visible and fill_at > 0.3 and fill_at < 0.9 and v.state != VillagerController.State.CHARMED, "fangs fill up behind him (%.2f)" % fill_at)
	await _shot_behind(f, v, "3_fangs")
	f._bite_fill = 0.5
	for k in 60:   # stepped away: they drain
		f.dracula.place_at(v.global_position - v.global_basis.z * 5.0, 0.0)
		await physics_frame
	_check(not v.bite_mark.visible and f._bite_fill == 0.0, "stepping away drains them")
	var ticks := 0
	while v.state != VillagerController.State.CHARMED and ticks < 200:
		_stand(f, v, 1.3)
		await physics_frame
		ticks += 1
	_check(ticks >= 30 and ticks <= 45, "he bites by himself after 0.5 to 0.75 s (%.2f s)" % (ticks / 60.0))
	await _wait(0.5)
	_check(is_equal_approx(Engine.time_scale, 1.0), "time runs again after the bite freeze")
	v._set_state(VillagerController.State.PATROL)   # again, at a full run into his back
	ticks = 0
	while v.state != VillagerController.State.CHARMED and ticks < 40:
		_stand(f, v, 2.4 - 0.12 * ticks)
		await physics_frame
		ticks += 1
	_check(v.state == VillagerController.State.CHARMED and ticks <= 14, "running into his back bites at once, before he is past him (%d ticks)" % ticks)
	await _wait(0.5)
	var at := v.global_position
	_stand(f, v, -1.2)   # right in front of him
	await _wait(2.0)
	_check(v.meter_value == 0.0 and v.global_position.distance_to(at) < 0.01, "a bitten guard stands still and sees nothing")
	_check(v.is_down and v.anim.current_animation == "Lying", "he lies on the ground")
	await _shot("4_charmed")
	f.dracula.place_at(Vector3(-2.5, 0, 2), 0.0)
	await _wait(v.charm_time)
	_check(v.state == VillagerController.State.PATROL, "he wakes up and patrols again")
	_check(not v.is_down, "he is back on his feet")
	f.sun_rig.set_target(-45.0, 45.0)
	await _wait(2.5)
	_check(not gate.is_open and grid.is_solid(cell), "shade on the crystal shuts the gate")
	var thumb: Vector2 = root.get_visible_rect().size * Vector2(0.3, 0.7)
	var back := -v.global_basis.z   # his lane lies in the shade now: free that way
	f.begin_drag_at(thumb)
	f.drag_to(thumb + Vector2(back.x, back.z) * 150.0)
	ticks = 0
	while v.state != VillagerController.State.CHARMED and ticks < 40:
		_stand(f, v, 2.4 - 0.12 * ticks)
		await physics_frame
		ticks += 1
	await _wait(2.0)
	at = f.dracula.global_position
	_check(v.state == VillagerController.State.CHARMED and at.distance_to(v.global_position) > 2.0, "a thumb held through the bite: he walks on after it (%.1f m away)" % at.distance_to(v.global_position))
	print("BiteGateCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)
