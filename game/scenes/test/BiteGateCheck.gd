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
	f._update_bite_target()
	_check(v.bite_mark.visible, "fangs shown")
	await _wait(0.4)
	_stand(f, v, 1.3)
	f._update_bite_target()
	await _shot("3_fangs")
	_stand(f, v, 1.3)
	f._update_bite_target()
	var press := InputEventScreenTouch.new()
	press.index = 1
	press.pressed = true
	press.position = f.run_camera.unproject_position(v.bite_mark.global_position)
	f._unhandled_input(press)
	_check(v.state == VillagerController.State.CHARMED, "tapping the fangs bites")
	await _wait(0.5)
	_check(is_equal_approx(Engine.time_scale, 1.0), "time runs again after the bite freeze")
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
	print("BiteGateCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)
