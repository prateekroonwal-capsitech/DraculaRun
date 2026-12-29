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
	f.sensor.set_active(false)
	for v in f.villagers():
		v.set_active(false)
	var keys: Array = level.find_children("*", "CryptKey", true, false)
	_check(keys.size() == 1 and level.goal.keys_left == 1, "one key, and the door asks for it")
	# The basics are taught in the intro levels: this one starts with the key.
	_check(coach.current_step() == "key", "the guide starts with the key (is '%s')" % coach.current_step())
	await _shot("g1_key")
	# Locked door: refused, with a message, and the guide's own line comes back.
	f.dracula.place_at(level.goal.global_position, 0.0)
	await _wait(0.5)
	_check(f.state == 2 and hint.text.begins_with("The door is locked"), "locked door: refused, says '%s'" % hint.text)
	var door: Vector3 = level.goal.door_position()
	await _wait(0.6)   # he walks up to the lock
	_check(f.dracula.is_busy() and f.dracula.global_position.distance_to(door) < 0.8, "he stands at the door and tries it")
	await _shot("g2_locked")
	f.dracula.place_at(level.start.global_position, 0.0)
	await _wait(4.0)
	_check(hint.text == TutorialCoach.TEXT["key"], "then the guide's line returns")
	# The key.
	f.dracula.place_at(keys[0].global_position, 0.0)
	await _wait(0.8)
	_check(keys[0].is_collected and level.goal.keys_left == 0, "the key is picked up")
	_check(coach.current_step() == "crypt", "the guide moves on to the crypt (is '%s')" % coach.current_step())
	await _shot("g3_found")
	f.dracula.place_at(level.start.global_position, 0.0)
	await _wait(0.3)
	f.dracula.place_at(level.goal.global_position, 0.0)
	await _wait(1.5)
	_check(f.state == ShadowRunFeature.LevelState.WON, "the door opens and the level is won (state %d)" % f.state)
	for i in 240:   # first he turns the key
		if absf(level.goal.leaves[0].rotation_degrees.y) > 60.0:
			break
		await process_frame
	_check(not level.goal.is_locked(), "the lock is off")
	_check(level.goal.leaves[0].rotation_degrees.y > 60.0 and level.goal.leaves[1].rotation_degrees.y < -60.0, "both leaves swing inwards")
	await _shot("g4_won")
	await _wait(2.5)
	_check(level.goal.leaves.all(func(l: Node3D) -> bool: return absf(l.rotation_degrees.y) < 0.1), "the door is shut again")
	_check(f.dracula.global_position.z < door.z - 1.0 and not f.dracula.body_visual.mesh.visible, "he went in")
	print("KeyCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)
