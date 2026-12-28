extends "res://game/scenes/test/FeedbackCheck.gd"
## Crossing the sun with the stick (headless, in real time), in the first level where he may run (Rooftop Gaps):
##   1. a wide strip, small push: he waits in the shade;
##   2. the same strip, pushed all the way: he runs over it, singed but alive, and the shade heals him;
##   3. a narrow strip, small push: he hops it.
##   godot --headless --path . res://game/scenes/test/RunOverCheck.tscn

const LEVEL := "Level06"

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var f := await _open(registry.get_service(&"scene") as SceneManager, LEVEL)
	for v in f.villagers():
		v.set_active(false)
	var wide := _find_strip(f, 2.0, 9.0)
	var narrow := _find_strip(f, 0.0, f.dracula.longest_hop)
	_check(not wide.is_empty() and not narrow.is_empty(), "a wide and a narrow strip of sun in %s" % LEVEL)
	if not wide.is_empty():
		f.dracula.place_at(wide.from, 0.0)
		await _wait(0.3)
		await _push(f, wide.dir, 0.4, 1.2)
		_check(f.dracula.global_position.distance_to(wide.to) > 1.5 and f.sensor.exposure == 0.0, "a small push: he waits in the shade (%.1f m from the far side, ring %.0f %%)" % [f.dracula.global_position.distance_to(wide.to), f.sensor.exposure])
		f.dracula.place_at(wide.from, 0.0)
		await _wait(0.3)
		var most := [0.0]   # a lambda cannot write to a plain local
		await _push(f, wide.dir, 1.0, 2.0, func() -> bool:
			most[0] = maxf(most[0], f.sensor.exposure)
			return f.dracula.global_position.distance_to(wide.to) < 0.25)
		_check(f.dracula.global_position.distance_to(wide.to) < 0.6, "pushed all the way: he is over a strip of %.1f m" % wide.width)
		_check(most[0] > 2.0 and most[0] < 45.0, "it costs him part of the ring (%.0f %%)" % most[0])
		await _wait(2.0)
		_check(f.sensor.exposure == 0.0 and f.state == ShadowRunFeature.LevelState.PLAYING, "the shade heals him")
	if not narrow.is_empty():
		f.dracula.place_at(narrow.from, 0.0)
		await _wait(0.3)
		await _push(f, narrow.dir, 0.4, 2.0, func() -> bool: return f.dracula.global_position.distance_to(narrow.to) < 0.25)
		_check(f.dracula.global_position.distance_to(narrow.to) < 0.6, "a small push: he hops a strip of %.1f m" % narrow.width)
	print("RunOverCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)

func _push(f: ShadowRunFeature, dir: Vector2, strength: float, seconds: float, until: Callable = func() -> bool: return false) -> void:
	var view := get_viewport().get_visible_rect().size
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	f.begin_drag_at(p0)
	var t := _clock
	while _clock - t < seconds and not until.call():
		f.drag_to(p0 + dir * strength * 160.0)
		await get_tree().process_frame
	f.end_drag_at(p0 + dir * strength * 160.0)

## A shaded place with a strip of sun between `least` and `most` metres wide in front of it.
func _find_strip(f: ShadowRunFeature, least: float, most: float) -> Dictionary:
	var g := f.level.grid
	var home := f.dracula.global_position
	var found := {}
	for i in range(0, g.cell_count(), 3):
		@warning_ignore("integer_division")
		var c := Vector2i(i % g.cols, i / g.cols)
		if not g.is_walkable(c):
			continue
		f.dracula.global_position = g.cell_center(c)
		for dir: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			var s := f._strip_ahead(dir)
			if s.size() == 2 and s[0].distance_to(s[1]) > least and s[0].distance_to(s[1]) <= most:
				found = {"from": g.cell_center(c), "to": s[1], "dir": dir, "width": s[0].distance_to(s[1])}
				break
		if not found.is_empty():
			break
	f.dracula.global_position = home
	return found
