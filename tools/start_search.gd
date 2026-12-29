extends SceneTree

## Finds start spots and start sun angles that make a level a real puzzle (blockout helper for
## tools/level_maps.py; LevelValidatorRunner stays the real check). One solve fills the solver's
## per-angle caches, then every candidate (cell near the start × start angle) is scored:
## adjustments to the goal (>= --need) and not trivial (turning the sun on the start spot alone
## must not reach the goal). Prints the best candidates in world metres.
## --bats=x,z;x,z;… instead checks lost-bat spots the validator's way (start→bat and bat→goal, the
## bat leg starting at the level's start sun angle, so the bat must be in shade there).
## --find-bats lists lost-bat spots instead: deep shade at the start sun angle, reachable from the
## start and on to the crypt, best = far from the camera rail (the main route) and worth >= 1 turn.
## --find-drops proposes the level's five drops of blood (DROPS in level_maps.py), all where the camera sees them: three on the
## way, one a few steps aside, and spots that cost another turn of the sun. "Turns" = the fewest that also find every key
## (minutes in a level with 3 or 4 keys; --no-turns leaves them out).
## godot --headless --path . --script tools/start_search.gd -- res://…/LevelNN.tscn [--box=x0,z0,x1,z1] [--need=1] [--range=az0,az1,el0,el1] [--bats=…]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var level := (load(args[0]) as PackedScene).instantiate() as ShadowLevel
	var game := level.get_node_or_null("Game")
	if game:
		level.remove_child(game)
		game.free()
	var need := 1
	var box := Rect2()
	var bats: Array[Vector3] = []
	for a in args:
		if a.begins_with("--bats="):
			for pair in a.substr(7).split(";"):
				var b := pair.split_floats(",")
				bats.append(Vector3(b[0], 0.0, b[1]))
		if a.begins_with("--need="):
			need = int(a.substr(7))
		elif a.begins_with("--box="):
			var v := a.substr(6).split_floats(",")
			box = Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])
		elif a.begins_with("--range="):
			var r := a.substr(8).split_floats(",")
			level.azimuth_min = r[0]
			level.azimuth_max = r[1]
			level.elevation_min = r[2]
			level.elevation_max = r[3]
	root.add_child(level)
	await physics_frame
	await physics_frame
	level.grid.build_static()
	var s := LevelSolver.new()
	if args.has("--find-drops"):
		_find_drops(s, level)
		quit(0)
		return
	var r0: Dictionary = s.solve(level)
	print("level as built: solvable=%s adjustments=%d trivial='%s' %s" % [r0.solvable, r0.adjustments, r0.trivial, r0.get("error", "")])
	var sp := level.start.global_position
	if box.size == Vector2.ZERO:
		box = Rect2(sp.x - 8.0, sp.z - 8.0, 16.0, 16.0)
	# Backwards: sun adjustments from every state to one that holds the goal (as in solve()).
	var goal_cells: Array[Vector2i] = s._goal_cells(level.goal.global_position)
	var dist := _dist_to(s, goal_cells)
	if args.has("--find-bats"):
		_find_bats(s, level, dist)
		quit(0)
		return
	if not bats.is_empty():
		_check_bats(s, level, bats, dist)
		quit(0)
		return
	var found: Array = []
	var g := level.grid
	for ey in range(0, s._ne, 2):
		for ax in range(0, s._na, 3):
			var a0: int = ey * s._na + ax
			var fp: PackedByteArray = s._fp(a0)
			var lab: PackedInt32Array = s._lab(a0)
			var mask: PackedByteArray = s._mask(a0)
			for i in g.cell_count():
				if fp[i] == 0 or not s._deep(mask, s._cell(i)):
					continue   # only deep shade: the game starts him there (no sunny edge)
				var c: Vector2i = s._cell(i)
				var w := g.cell_center(c)
				if not box.has_point(Vector2(w.x, w.z)) or (c.x % 2) != 0 or (c.y % 2) != 0:
					continue
				var adj: int = dist.get(s._state(a0, lab[i]), -1)
				if adj < need:
					continue
				if s._sweep_reaches_goal(a0, c, goal_cells) != "":
					continue
				found.append([adj, w.x, w.z, s._az_of(a0), s._el_of(a0)])
	# Closest to the level's start spot first, then closest to its start sun angle.
	var sun0 := Vector2(level.sun_start_azimuth, level.sun_start_elevation)
	var cost := func(p: Array) -> float:
		return Vector2(p[1], p[2]).distance_to(Vector2(sp.x, sp.z)) + 0.05 * Vector2(p[3], p[4]).distance_to(sun0)
	found.sort_custom(func(p: Array, q: Array) -> bool: return cost.call(p) < cost.call(q))
	print("%d candidates (adjustments >= %d, not trivial) in box %s; closest to the start first:" % [found.size(), need, box])
	for f in found.slice(0, 25):
		print("  adj %d  start (%.1f, %.1f)  sun az %.1f el %.1f" % f)
	quit(0)

## Sun adjustments from every state to one holding `cells` (backwards, as in LevelSolver.solve).
func _dist_to(s: LevelSolver, cells: Array[Vector2i]) -> Dictionary:
	var dist := {}
	var frontier: Array[int] = []
	for a in s._na * s._ne:
		var lab: PackedInt32Array = s._lab(a)
		for c in cells:
			var l := lab[s._grid.index_of(c)]
			if l >= 0 and not dist.has(s._state(a, l)):
				dist[s._state(a, l)] = 0
				frontier.append(s._state(a, l))
	var k := 0
	while not frontier.is_empty() and k < s.max_adjustments:
		k += 1
		frontier = s._expand(frontier, dist, k)
	return dist

func _find_bats(s: LevelSolver, level: ShadowLevel, dist_goal: Dictionary) -> void:
	var g := level.grid
	var a0: int = s._nearest_index(s._els, level.sun_start_elevation) * s._na + s._nearest_index(s._azs, level.sun_start_azimuth)
	var sc: Vector2i = s._nearest_open(s._mask(a0), g.cell_at(level.start.global_position), 2)
	# Sun moves are reversible, so the backwards search from the start cell is start → anywhere.
	var from_start := {}
	from_start[s._state(a0, s._lab(a0)[g.index_of(sc)])] = 0
	var frontier: Array[int] = [s._state(a0, s._lab(a0)[g.index_of(sc)])]
	var k := 0
	while not frontier.is_empty() and k < s.max_adjustments:
		k += 1
		frontier = s._expand(frontier, from_start, k)
	var found: Array = []
	for i in g.cell_count():
		var c: Vector2i = s._cell(i)
		if (c.x % 2) != 0 or (c.y % 2) != 0 or not s._deep(s._mask(a0), c):
			continue
		var home: int = dist_goal.get(s._state(a0, s._lab(a0)[i]), -1)
		if home < 0:
			continue
		var cost := 99
		for a in s._na * s._ne:
			var l: int = s._lab(a)[i]
			if l >= 0:
				cost = mini(cost, from_start.get(s._state(a, l), 99))
		if cost == 99 or (not level.sun_steerable and cost + home > 0):
			continue
		var w := g.cell_center(c)
		var off := INF
		for r in level.camera_rail:
			off = minf(off, Vector2(r.x - w.x, r.z - w.z).length())
		for n in level.find_children("*", "HideSpot", true, false):
			if (n as Node3D).global_position.distance_to(w) < 2.0:
				off = -1.0   # would sit inside a hiding spot
		if off >= 1.5:   # narrow streets: 6 m wide, the route down the middle
			found.append([mini(cost, 2) * 4.0 + off, w.x, w.z, off, cost, home])
	found.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var shown: Array[Vector2] = []
	for f in found:   # one per neighbourhood
		var at := Vector2(f[1], f[2])
		if shown.any(func(o: Vector2) -> bool: return o.distance_to(at) < 4.0):
			continue
		shown.append(at)
		print("  BAT (%.1f, %.1f) %.1f m off the route, start→bat %d, bat→goal %d" % [f[1], f[2], f[3], f[4], f[5]])
		if shown.size() >= 8:
			break
	if shown.is_empty():
		print("  BAT none")

func _check_bats(s: LevelSolver, level: ShadowLevel, bats: Array[Vector3], dist_goal: Dictionary) -> void:
	var a0: int = s._nearest_index(s._els, level.sun_start_elevation) * s._na + s._nearest_index(s._azs, level.sun_start_azimuth)
	var g := level.grid
	var sc: Vector2i = s._nearest_open(s._mask(a0), g.cell_at(level.start.global_position), 2)
	var s0: int = s._state(a0, s._lab(a0)[g.index_of(sc)])
	for bp in bats:
		var to_bat: Dictionary = _dist_to(s, s._goal_cells(bp))
		var bc: Vector2i = s._nearest_open(s._mask(a0), g.cell_at(bp), 2)
		var from_bat := "bat not in shade at the start angle"
		if bc.x >= 0:
			var st: int = s._state(a0, s._lab(a0)[g.index_of(bc)])
			from_bat = "ok (%d sun moves)" % dist_goal[st] if dist_goal.has(st) else "UNREACHABLE"
		print("  bat (%.1f, %.1f): start→bat %s, bat→goal %s" % [bp.x, bp.z,
			"ok (%d sun moves)" % to_bat[s0] if to_bat.has(s0) else "UNREACHABLE", from_bat])

func _find_drops(s: LevelSolver, level: ShadowLevel) -> void:
	var g := level.grid
	var rail := level.camera_rail
	s.max_adjustments = 0   # only fill the caches
	s.solve(level)
	var angles: Array = range(s._na * s._ne)
	var total := {}   # state -> fewest turns from the start past it to the crypt, with every key
	var least := level.min_sun_turns
	var uncounted := level.auto_sun or OS.get_cmdline_user_args().has("--no-turns")   # quick: every spot counts as "no extra turn"
	if level.auto_sun:   # its sun turns by itself: only the angles where it stops count
		angles = Array(level.auto_sun_keys).map(func(a: Vector2) -> int: return s._nearest_index(s._els, a.y) * s._na + s._nearest_index(s._azs, a.x))
	elif not uncounted:
		var keys: Array = level.find_children("*", "CryptKey", true, false).map(func(k: Node3D) -> Array[Vector2i]: return s._goal_cells(k.global_position))
		var from: Array[int] = [s._state(s._a0, s._lab(s._a0)[g.index_of(s._start_cell(s._mask(s._a0), level))])]
		var there := _turns_from(s, from, keys, least + 1)
		var ends := {}
		for a in s._na * s._ne:
			for c in s._goal_cells(level.goal.global_position):
				if s._lab(a)[g.index_of(c)] >= 0:
					ends[s._state(a, s._lab(a)[g.index_of(c)])] = true
		from.assign(ends.keys())
		var back := _turns_from(s, from, keys, least + 1)   # a turn can be taken back, so this is also the way to the crypt
		for m in there.size():
			for n in back.size():
				if m | n == there.size() - 1:
					for st: int in there[m]:
						if back[n].has(st):
							total[st] = mini(total.get(st, 99), there[m][st] + back[n][st])
	var busy: Array[Vector3] = []
	for n: Node3D in level.find_children("*", "Node3D", true, false):
		if n is HideSpot or n is LostBat or n is SunGate or n is Crow or n is Cat:
			busy.append(n.global_position)
	var roofs := level.building_boxes()
	var all: Array[Dictionary] = []
	for i in g.cell_count():
		var c: Vector2i = s._cell(i)
		if (c.x + c.y) % 2 != 0 or g.is_solid(c):
			continue
		var at := g.cell_center(c)
		var near := 0
		for r in rail.size():
			if rail[r].distance_squared_to(at) < rail[near].distance_squared_to(at):
				near = r
		var off := rail[near].distance_to(at)
		if off > 9.0 or at.distance_to(level.start.global_position) < 3.5 or at.distance_to(level.goal.global_position) < 3.5 \
				or busy.any(func(b: Vector3) -> bool: return Vector2(b.x - at.x, b.z - at.z).length() < 2.4):
			continue
		var shade := 0
		var turns := 99
		for a: int in angles:
			if s._lab(a)[i] < 0 or not s._deep(s._mask(a), c):
				continue
			turns = mini(turns, 0 if uncounted else total.get(s._state(a, s._lab(a)[i]), 99))
			shade += 1
		if turns == 99:
			continue
		# In the picture for at least 1.5 m of the way (the camera stands 7.6 m over and 5.2 m behind him, 40 degrees wide), no house before it.
		var eye := Vector3(0.0, 7.6, 5.2)
		var clear := func(from: Vector3) -> bool:
			return not roofs.any(func(b: AABB) -> bool: return b.intersects_segment(at + Vector3.UP * 0.7, from + eye) != null)
		var seen := 0
		for r: Vector3 in rail:
			var ahead := r.z - at.z
			if ahead > -1.0 and ahead < 12.0 and absf(r.x - at.x) < (8.7 + ahead * 0.81) * 0.31 and clear.call(r):
				seen += 1
		if seen < 3 or not clear.call(at):
			continue
		all.append({"at": at, "way": near * 0.5, "off": off, "shade": float(shade) / angles.size(), "turns": turns, "lit": s._mask(s._a0)[i] == 0})
	var length := rail.size() * 0.5
	var picks: Array[Dictionary] = []
	var easy := all.filter(func(p: Dictionary) -> bool: return p.turns <= least)
	for share: float in [0.2, 0.5, 0.8]:
		_pick("way", easy.filter(func(p: Dictionary) -> bool: return p.off < 1.5), 1, picks,
			func(p: Dictionary) -> float: return p.shade - absf(p.way / length - share) * 4.0 + minf(p.off, 0.8) * 0.2)
	_pick("aside", easy.filter(func(p: Dictionary) -> bool: return p.off > 2.0), 2, picks,
		func(p: Dictionary) -> float: return p.shade - absf(p.off - 4.0) * 0.1)
	# More turns than the level needs; in the first levels there may be none: then one that lies in the sun at the start.
	_pick("turn", all.filter(func(p: Dictionary) -> bool: return p.turns > least or p.lit), 8, picks,
		func(p: Dictionary) -> float: return p.turns * 2.0 - p.shade - absf(p.off - 3.0) * 0.1)
	for p in picks:
		print("  %-5s (%.1f, %.1f) at %.0f of %.0f m, %.1f m off, in shade at %d %%, turns %d (level %d)" % [
			p.kind, p.at.x, p.at.z, p.way, length, p.off, p.shade * 100.0, p.turns, least])

## The best `count` spots by `score`, not close to what is picked already.
func _pick(kind: String, from: Array, count: int, picks: Array[Dictionary], score: Callable) -> void:
	from.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return score.call(p) > score.call(q))
	for p: Dictionary in from:
		if count > 0 and picks.all(func(q: Dictionary) -> bool: return q.at.distance_to(p.at) > 5.0):
			count -= 1
			p["kind"] = kind
			picks.append(p)

## Fewest turns from the states `from` to every other one, for each set of keys found on the way: result[set][state]
## (LevelSolver.key_adjustments, but all of it).
func _turns_from(s: LevelSolver, from: Array[int], keys: Array, most: int) -> Array[Dictionary]:
	var dist: Array[Dictionary] = []
	var frontier: Array = []
	for m in 1 << keys.size():
		dist.append({})
		frontier.append([] as Array[int])
	var fresh: Array = from.map(func(st: int) -> Array: return [st, 0])
	for k in most + 1:
		if k > 0:
			for m in dist.size():
				var edge: Array[int] = frontier[m]
				frontier[m] = [] as Array[int]
				if not edge.is_empty():
					for st in s._expand(edge, dist[m], k):
						fresh.append([st, m])
		for f: Array in fresh:
			var m: int = f[1]
			for i in keys.size():
				if s._in_region(f[0], keys[i]):
					m |= 1 << i
			if m == f[1] or not dist[m].has(f[0]):
				dist[m][f[0]] = k
				(frontier[m] as Array[int]).append(f[0])
		fresh.clear()
	return dist
