extends SceneTree
## Level tuning: how many sun turns every spot of a steered level needs (LevelSolver's own rules).
## Prints each target (keys, bats, crypt), each sun gate's open angles, what is lit at the start, and a map:
## digit = fewest turns from the start, '-' shade never reached, '.' always sunlit, '#' solid.
## godot --headless --path . --script tools/reach_turns.gd -- res://…/LevelNN.tscn [row step]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var level := (load(a[0]) as PackedScene).instantiate() as ShadowLevel
	var game := level.get_node_or_null("Game")
	level.remove_child(game)
	game.free()
	root.add_child(level)
	for i in 3:
		await physics_frame
	var g := level.grid
	g.build_static()
	var s := LevelSolver.new()
	s.max_adjustments = 0   # only fill the caches
	s.solve(level)
	for gate: SunGate in level.find_children("*", "SunGate", true, false):
		print("gate %s open at (az: el list):" % gate.name)
		for x in range(0, s._na, 4):
			var els := ""
			for y in s._ne:
				if gate.lit_at(SunRig.direction_from_angles(s._azs[x], s._els[y])):
					els += "%d " % int(s._els[y])
			if els != "":
				print("   %d: %s" % [int(s._azs[x]), els])
	var a0: int = s._nearest_index(s._els, level.sun_start_elevation) * s._na + s._nearest_index(s._azs, level.sun_start_azimuth)
	var start := s._start_cell(s._mask(a0), level)
	if start.x < 0:
		print("START NOT IN SHADE")
		quit(1)
		return
	var n := g.cell_count()
	var dist := {}
	var frontier: Array[int] = [s._state(a0, s._lab(a0)[g.index_of(start)])]
	dist[frontier[0]] = 0
	var k := 0
	while not frontier.is_empty() and k < 8:
		k += 1
		frontier = s._expand(frontier, dist, k)
	var best := PackedByteArray()
	best.resize(n)
	best.fill(99)
	var ever := PackedByteArray()
	ever.resize(n)
	for ang in s._na * s._ne:
		var lab: PackedInt32Array = s._lab(ang)
		for c in n:
			if lab[c] >= 0:
				ever[c] = 1
				var d: int = dist.get(s._state(ang, lab[c]), 99)
				if d < best[c]:
					best[c] = d
	var targets: Array = level.find_children("*", "LostBat", true, false)
	targets.append(level.goal)
	for t: Node3D in targets:
		var m := 99
		for c in s._goal_cells(t.global_position):
			m = mini(m, best[g.index_of(c)])
		print("target %s at (%.1f, %.1f): %s" % [t.name, t.global_position.x, t.global_position.z, "%d turns" % m if m < 99 else "UNREACHED"])
	s.max_adjustments = 10
	var keys := level.find_children("*", "CryptKey", true, false)
	print("WHOLE LEVEL: %d keys, then the crypt: %d turns" % [keys.size(), s.key_adjustments(level, keys)])
	print("start cell %s = %s" % [start, g.cell_center(start)])
	var step := int(a[1]) if a.size() > 1 else 3
	for y in range(g.rows - 1, -1, -step):
		var row := ""
		for x in range(0, g.cols, 2):
			var i := g.index_of(Vector2i(x, y))
			row += "#" if g.is_solid(Vector2i(x, y)) else (str(best[i]) if best[i] < 99 else ("-" if ever[i] else "."))
		print("%5.0f %s" % [g.cell_center(Vector2i(0, y)).z, row])
	quit()
