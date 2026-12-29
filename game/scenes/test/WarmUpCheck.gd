extends SceneTree

## Nothing may be compiled once the loading curtain opens: a phone freezes 0.2-0.7 s for each new material, in the
## middle of the opening flight, at the first gate or as he catches fire (2026-12-23: his own materials were lost in the
## warm-up of his ash, he was off screen while his effects were warmed up, and hiding him hid his light too, which gave
## every shader on screen a new version). Needs a window (headless compiles
## nothing) and one run per level, because each thing compiles only once per run:
##   godot --path . --resolution 432x960 -s res://game/scenes/test/WarmUpCheck.gd -- Intro01 [--caught]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	RenderScaler.wanted = true   # as on a phone: the 3D picture in a view of its own
	var services: Node = load("res://game/autoloads/GameService.gd").new()
	services.name = "GameService"
	root.add_child(services)
	var args := OS.get_cmdline_user_args()
	var level := args[0] if args else "Intro01"
	var scene: Node = root.get_node("ServiceRegistry").get_service(&"scene")
	scene.go_to("res://game/scenes/gameplay/shadow_run/levels/%s.tscn" % level)
	var f: ShadowRunFeature = null
	while f == null or f.state == ShadowRunFeature.LevelState.LOADING:
		await process_frame
		f = current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if current_scene else null
	var before := _compiled()
	var late := {}
	while not f.is_running():
		f.close_story_card()
		await process_frame
	await create_timer(1.0).timeout
	late["flight"] = _compiled() - before
	before = _compiled()
	var eye := Node3D.new()
	current_scene.add_child(eye)
	for p: Vector3 in f.level.camera_rail:   # every view on the way to the crypt; the steps below stay near the start
		eye.global_position = p
		f.run_camera.follow(eye)
		await process_frame
	f.run_camera.follow(f.dracula)
	late["route"] = _compiled() - before
	var body := f.dracula.body_visual.mesh
	var own := true
	for i in body.mesh.get_surface_count():
		own = own and body.get_surface_override_material(i) != null
	for what: String in ["walk", "gate and key", "fly", "hide", "death"]:
		before = _compiled()
		match what:
			"walk":
				f.begin_drag_at(Vector2(150, 700))
				f.drag_to(Vector2(150, 550))
				f.sun_rig.set_target(f.sun_rig.azimuth_max, f.sun_rig.target_elevation)
			"gate and key":
				f._fx.dust_at(f.dracula.global_position, 2.0, 0.0)
				f._fx.sparkle_at(f.dracula.global_position + Vector3.UP)
			"fly":
				f.end_drag_at(Vector2(150, 550))
				f.dracula.stop_soon()
				f.hud.set_fly_button(2)
				f.dracula.flight.show_landing(f.dracula.global_position + Vector3(0.6, 0.0, 0.6))
				await create_timer(0.3).timeout
				f.dracula.flight.show_landing(Vector3.INF)
				late["ring"] = _compiled() - before   # part of "fly"
				f._fly_to(f.dracula.global_position)
			"hide":
				f.dracula.hide_in(f.dracula.global_position)
			"death":
				f.dracula.leave_hiding()
				if args.has("--caught"):
					f.dracula.play_caught_death()
				else:
					f.force_death()
		await create_timer(4.0 if what == "death" else 1.0).timeout
		late[what] = _compiled() - before
	var ok: bool = own and before > 0 and late.values().max() == 0
	print("WarmUpCheck %s: compiled late %s, Dracula wears his own materials %s: %s" % [level, late, own, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

func _compiled() -> int:
	var n := 0
	for info: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(info)
	return n
