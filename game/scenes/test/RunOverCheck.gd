extends "res://game/scenes/test/FeedbackCheck.gd"
## Into the sun with the stick (headless, in real time), in Rooftop Gaps:
##   1. he walks out into the sun and on, without a stop, and burns; the shade heals him;
##   2. pushed all the way he gets over a strip of sun, singed but alive;
##   3. whoever stays in the sun burns to ash.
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
	var strip := _find_strip(f, 1.6, 2.6, 2.6)
	_check(not strip.is_empty(), "a strip of sun in %s" % LEVEL)
	if not strip.is_empty():
		for push: float in [0.5, 1.0]:
			f.dracula.place_at(strip.from, atan2(-strip.dir.x, -strip.dir.y))
			f.sensor.reset()
			await _wait(0.3)
			var most := [0.0, INF]   # the fullest ring, his slowest pace in the sun. (A lambda cannot write to a plain local.)
			await _push(f, strip.dir, push, 3.0, func() -> bool:
				most[0] = maxf(most[0], f.sensor.exposure)
				if f.sensor.exposure_fraction > 0.0:
					most[1] = minf(most[1], f.dracula.get_cur_speed())
				return _is_over(f, strip) and f.sensor.exposure_fraction == 0.0)
			_check(_is_over(f, strip) and most[1] > 1.5, "pushed %.0f %%: over %.1f m of sun without a stop (slowest %.1f m/s)" % [push * 100.0, strip.width, most[1]])
			_check(most[0] > 5.0 and most[0] < 100.0, "it costs him part of the ring (%.0f %%)" % most[0])
		_check(f.level.grid.is_walkable(f.level.grid.cell_at(f.dracula.global_position)), "let go at a run: he stops in the shade")
		await _until(func() -> bool: return f.sensor.exposure == 0.0, 5.0)
		_check(f.sensor.exposure == 0.0 and f.state == ShadowRunFeature.LevelState.PLAYING, "the shade heals him")
		var reach := minf(f.sensor.burn_metres, f.dracula.sun_speed * 100.0 / f.sensor.burn_rate)   # or speed times seconds to ash
		var wide := _find_strip(f, reach + 1.5, 20.0, 20.0)
		_check(not wide.is_empty(), "a square of sun, %.1f m across" % (reach + 1.5))
		if not wide.is_empty():   # how far he gets at a run, before he burns
			f.dracula.place_at(wide.from, atan2(-wide.dir.x, -wide.dir.y))
			await _wait(0.3)
			var from := [Vector3.INF]
			await _push(f, wide.dir, 1.0, 6.0, func() -> bool:
				if from[0] == Vector3.INF and f.sensor.exposure_fraction == 1.0:
					from[0] = f.dracula.global_position
				return not f.is_running())
			var far: float = f.dracula.global_position.distance_to(from[0])
			_check(not f.is_running() and absf(far - reach) < 1.0, "he runs out into it: ash after %.1f m (reckoned %.1f m)" % [far, reach])
	print("RunOverCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)

## Is he past the strip? He may walk along the edge first and cross beside the place found here.
func _is_over(f: ShadowRunFeature, strip: Dictionary) -> bool:
	var dir := Vector3(strip.dir.x, 0.0, strip.dir.y)
	return (f.dracula.global_position - strip.from).dot(dir) > (strip.to - strip.from).dot(dir) - 0.5

func _push(f: ShadowRunFeature, dir: Vector2, strength: float, seconds: float, until: Callable = func() -> bool: return false) -> void:
	var view := get_viewport().get_visible_rect().size
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	f.begin_drag_at(p0)
	var t := _clock
	while _clock - t < seconds and not until.call():
		f.drag_to(p0 + dir * strength * 160.0)
		await get_tree().process_frame
	f.end_drag_at(p0 + dir * strength * 160.0)

## A shaded place with a strip of sun between `least` and `most` metres wide in front of it, looked for up to `reach` metres on.
func _find_strip(f: ShadowRunFeature, least: float, most: float, reach: float) -> Dictionary:
	var g := f.level.grid
	var home := f.dracula.global_position
	var found := {}
	for i in range(0, g.cell_count(), 3):
		@warning_ignore("integer_division")
		var c := Vector2i(i % g.cols, i / g.cols)
		if not g.is_deep_shade(c):
			continue
		f.dracula.global_position = g.cell_center(c)
		for dir: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			var s := f._strip_ahead(dir, reach)
			if s.size() == 2 and s[0].distance_to(s[1]) > least and s[0].distance_to(s[1]) <= most:
				var way := s[1] - g.cell_center(c)
				found = {"from": g.cell_center(c), "to": s[1], "dir": Vector2(way.x, way.z).normalized(), "width": s[0].distance_to(s[1])}
				break
		if not found.is_empty():
			break
	f.dracula.global_position = home
	return found
