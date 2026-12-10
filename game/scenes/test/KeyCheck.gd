extends SceneTree
## Level 1 guide and crypt lock check, in the real game: every guide step appears and ends when the
## player does it, and the locked door refuses Dracula (with a message) until the key is found.
## godot --headless --path . --script res://game/scenes/test/KeyCheck.gd [-- --shots=<dir>]   (exit 0 = pass)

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
	await _wait(0.8)
	await process_frame
	root.get_texture().get_image().save_png(_shots + "/" + file + ".png")

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
	var services: Node = load("res://game/autoloads/GameService.gd").new()
	services.name = "GameService"
	root.add_child(services)
	var level := (load("res://game/scenes/gameplay/shadow_run/levels/Level01.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	var f := level.get_node("Game/ShadowRunFeature")
	for i in 3000:
		await physics_frame
		f._save = null             # never touch the player's progress
		paused = false             # the act card pauses the tree
		if f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.state == 2:   # PLAYING
			break
	_check(f.state == 2 and f.hud != null, "level plays")
	for card in root.find_children("*", "StoryCard", true, false):
		card.hide()
	await _wait(1.5)
	var coach: TutorialCoach = f.find_children("*", "TutorialCoach", true, false)[0]
	var hint: Label = f.hud._hint
	# 1 sun: cannot burn him, a real turn ends the step.
	_check(coach.current_step() == "sun", "step 1 turn the sun (is '%s')" % coach.current_step())
	await _shot("g1_sun")
	f._on_sun_drag_started()
	f.sun_rig.set_target(level.azimuth_min, 50.0)
	await _wait(2.0)
	_check(f.sensor.exposure == 0.0, "the first turn cannot burn him")
	f.sun_rig.set_target(57.0, 40.0)
	f._on_sun_drag_ended()
	await _wait(1.0)
	_check(coach.current_step() == "move", "step 2 walk (is '%s')" % coach.current_step())
	_check(not f.sun_guard_enabled, "the sun is free again")
	await _shot("g2_move")
	f.sensor.set_active(false)
	f.dracula.place_at(f.dracula.global_position + Vector3(0, 0, -3.5), 0.0)
	await _wait(0.5)
	_check(coach.current_step() == "key", "step 3 find the key (is '%s')" % coach.current_step())
	await _shot("g3_key")
	# Locked door.
	f.dracula.place_at(Vector3(0, 0, -45.5), 0.0)
	await _wait(0.3)
	for v in f.villagers():
		v.set_active(false)
	f.dracula.place_at(level.goal.global_position, 0.0)
	await _wait(0.6)
	_check(f.state == 2 and hint.text.contains("locked"), "locked door: refused, says '%s'" % hint.text)
	await _shot("g4_locked")
	await _wait(4.0)
	_check(hint.text == TutorialCoach.TEXT[coach.current_step()], "then the guide's line returns")
	# Key.
	var key: Node3D = level.find_children("*", "CryptKey", true, false)[0]
	f.dracula.place_at(key.global_position + Vector3(0, 0, 4), 0.0)
	await _wait(8.0)   # the guard tip (met at the door) runs out
	await _shot("g5_at_key")
	f.dracula.place_at(key.global_position, 0.0)
	await _wait(0.8)
	_check(level.goal.keys_left == 0 and coach.current_step() == "crypt", "key found: step 4 crypt (is '%s')" % coach.current_step())
	_check(not level.goal.lock_mark.visible, "the lock is gone from the door")
	await _shot("g6_crypt")
	_check(not coach._tips.has("guard"), "the guard tip was shown")
	f.dracula.place_at(level.goal.global_position, 0.0)
	await _wait(0.8)
	_check(f.state == 5, "the door opens (state %d, want 5)" % f.state)
	print("KeyCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)
