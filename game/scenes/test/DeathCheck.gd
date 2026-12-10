extends SceneTree
## Both deaths in the real game: each ends in the right Game Over within 1-2.2 s.
## One run per death: add --caught for the second.
## godot --path . --resolution 540x960 --script res://game/scenes/test/DeathCheck.gd -- [--caught] [--shots=<dir>]   (exit 0 = pass)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	var bad := 0
	var services: Node = load("res://game/autoloads/GameService.gd").new()
	services.name = "GameService"
	root.add_child(services)
	var cause := "caught" if "--caught" in OS.get_cmdline_user_args() else "sunlight"
	var level := (load("res://game/scenes/gameplay/shadow_run/levels/Level02.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	var f := level.get_node("Game/ShadowRunFeature")
	for i in 3000:
		await physics_frame
		f._save = null   # never touch the player's progress
		paused = false
		if f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.state == 2:
			break
	await create_timer(1.5).timeout
	var got: Array[String] = []
	f.dracula.death_finished.connect(func(c: String) -> void: got.append(c))
	var t0 := Time.get_ticks_msec()
	if cause == "caught":
		f._on_caught(null)
	else:
		f.force_death()
	var n := 0
	while got.is_empty() and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
		if shots != "" and Time.get_ticks_msec() - t0 >= n * 130:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%02d.png" % [shots, cause, n])
			n += 1
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	var ok: bool = got == [cause] and took > 1.0 and took < 2.2
	print("  %s %s: %s after %.2f s" % ["ok  " if ok else "FAIL", cause, got, took])
	if not ok:
		bad += 1
	print("DeathCheck: %s" % ("PASS" if bad == 0 else "FAIL"))
	quit(0 if bad == 0 else 1)
