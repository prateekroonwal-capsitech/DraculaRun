extends "res://game/scenes/test/FeedbackCheck.gd"
## Nobody wins a level by just running through the light. For the levels 1 to 15: the way from the start over the keys to the door on which
## he gets the least far from the shade, the sun never turned. It has to be farther than he can (ShadowSensor.burn_metres), and he really
## walks it, the stick pushed all the way, the ring empty before every stretch of light: he must burn. The guards are switched off. Where the sun
## moves by itself the way is only measured.
##   godot --headless --fixed-fps 60 --path . res://game/scenes/test/RunThroughCheck.tscn [-- --levels=1,3 --metres=4]

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP, Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const FARTHEST := 4.4   # m of light in one go: no need to look farther

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	var only: PackedStringArray = []
	var metres := 0.0   # try another ShadowSensor.burn_metres
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			only = a.substr(9).split(",")
		elif a.begins_with("--metres="):
			metres = float(a.substr(9))
	for i in catalog.get_level_count():
		if only.is_empty() or only.has(str(i + 1)):
			var f := await _open(registry.get_service(&"scene") as SceneManager, catalog.get_entry(i).scene_path.get_file().get_basename())
			if f and not f.level.is_sunrise():
				if metres > 0.0:
					f.sensor.burn_metres = metres
				await _try(i + 1, f)
	print("RunThroughCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)

func _try(num: int, f: ShadowRunFeature) -> void:
	for v in f.villagers():
		v.set_active(false)
	var g := f.level.grid
	var at := g.nearest_walkable(g.cell_at(f.dracula.global_position), 3)
	var stops: Array[Vector2i] = []
	for key in f._keys:
		stops.append(g._nearest_open(g.cell_at(key.global_position)))
	stops.append(g._nearest_open(g.cell_at(f.level.goal.global_position)))
	var least := 0.0
	var paths: Array[Array] = []
	for s in stops:
		if _way_to(f, at, s, true).is_empty():
			_check(true, "level %d: no way to the door before the sun opens a gate" % num)
			return
		var way := _way_to(f, at, s)
		if way.is_empty():
			_check(true, "level %d: more than %.1f m of light in one go" % [num, FARTHEST])
			return
		least = maxf(least, way.metres)
		paths.append(way.path)
		at = s
	_check(least > f.sensor.burn_metres, "level %d: %.1f m of light in one go at least, he gets %.1f m" % [num, least, f.sensor.burn_metres])
	if f.level.auto_sun:
		return
	for path in paths:
		await _walk(f, path)
	var left := f.dracula.global_position.distance_to(g.cell_center(stops[-1]))
	if f.is_running() and left > 1.5:
		print("  --   level %d: he got stuck %.1f m from the door" % [num, left])
	_check(not f.is_running() and f.state != ShadowRunFeature.LevelState.WON or left > 1.5, "level %d: he runs that way and burns, %.1f m from the door" % [num, left])

## The way from `from` to `to` on which he gets the least far from the shade he left (round a corner as well): the cells, and how far (m).
## Empty: farther than FARTHEST. `no_sun`: any way at all.
func _way_to(f: ShadowRunFeature, from: Vector2i, to: Vector2i, no_sun := false) -> Dictionary:
	var g := f.level.grid
	var kind := PackedByteArray()   # 0 closed, 1 light, 2 shade with room for all of him
	kind.resize(g.cell_count())
	for i in kind.size():
		if g._solid[i] == 0:
			kind[i] = 2 if no_sun or _has_room(f, Vector2i(i % g.cols, i / g.cols)) else 1
	var goal := g.index_of(to)
	kind[goal] = 2   # a key can lie in the light
	kind[g.index_of(from)] = 2
	var came := {g.index_of(from): PackedInt32Array()}   # shaded cell -> the cells back to the shaded one before it
	var back := PackedInt32Array()                       # lit cell -> the cell before it
	var seen := PackedInt32Array()                       # lit cell -> the last search that was there
	back.resize(kind.size())
	seen.resize(kind.size())
	var search := 0
	var metres := 0.0
	while metres <= FARTHEST and not came.has(goal):
		var todo: Array = came.keys()
		var k := 0
		while k < todo.size() and not came.has(goal):
			var c: int = todo[k]
			var here := Vector2i(c % g.cols, c / g.cols)
			var lit := PackedInt32Array([c])
			var j := 0
			k += 1
			search += 1
			while j < lit.size():
				var a := lit[j]
				var x := a % g.cols
				var y := a / g.cols
				j += 1
				for d in DIRS:
					var nx := x + d.x
					var ny := y + d.y
					if nx < 0 or ny < 0 or nx >= g.cols or ny >= g.rows:
						continue
					var n := ny * g.cols + nx
					if kind[n] == 0 or kind[y * g.cols + nx] == 0 or kind[ny * g.cols + x] == 0:
						continue
					if kind[n] == 2:
						if not came.has(n):
							var way := PackedInt32Array([a])
							while way[-1] != c:
								way.append(back[way[-1]])
							came[n] = way
							todo.append(n)
					elif seen[n] != search and Vector2(nx - here.x, ny - here.y).length() * g.cell_size <= metres + 0.01:
						seen[n] = search
						back[n] = a
						lit.append(n)
		metres += 0.2
	if not came.has(goal):
		return {}
	var path: Array[Vector2i] = [to]
	while not came[goal].is_empty():
		for c in came[goal]:
			path.append(Vector2i(c % g.cols, c / g.cols))
		goal = came[goal][-1]
	path.reverse()
	return {"metres": metres - 0.2, "path": path}

## Along the cells with the stick pushed all the way. Before every stretch of light he stands right in the last shaded cell until the ring is empty:
## nobody plays it better than that.
func _walk(f: ShadowRunFeature, path: Array[Vector2i]) -> void:
	var stuck := 0
	var g := f.level.grid
	var view := get_viewport().get_visible_rect().size
	var p0 := Vector2(view.x * 0.25, view.y * 0.7)
	f.begin_drag_at(p0)
	for k in path.size():
		var t := _clock
		while f.is_running() and _clock - t < 1.0:
			var to := g.cell_center(path[k]) - f.dracula.global_position
			to.y = 0.0
			if to.length() < 0.4:
				break
			f.drag_to(p0 + Vector2(to.x, to.z).normalized() * 160.0)
			await get_tree().process_frame
		stuck = stuck + 1 if _clock - t >= 1.0 else 0
		if stuck > 2:
			break
		if k + 1 < path.size() and f.is_running() and _has_room(f, path[k]) and not _has_room(f, path[k + 1]):
			f.end_drag_at(p0)
			var on := g.cell_center(path[k + 1]) - g.cell_center(path[k])
			f.dracula.place_at(g.cell_center(path[k]), atan2(-on.x, -on.z))
			await _until(func() -> bool: return f.sensor.exposure == 0.0, 4.0)
			f.begin_drag_at(p0)
	f.end_drag_at(p0)

## Is all of him in the shade when he stands there?
func _has_room(f: ShadowRunFeature, c: Vector2i) -> bool:
	return f.level.grid.is_shaded(c) and f.sensor.is_safe_at(f.level.grid.cell_center(c), f.dracula.global_position)
