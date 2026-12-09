extends SceneTree
## Auto-sun levels: map of what Dracula can reach over the sun schedule, using LevelSolver's
## own sweep / walk rules (blockout helper; LevelValidatorRunner is the real check).
## Prints per key the reached cells; legend R reached at this key, s survives the next sweep,
## H hide entry, o shade not reached, . sun, # solid, S start, G goal.
## godot --headless --path . --script tools/schedule_preview.gd -- res://…/LevelNN.tscn [row_step]
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var level := (load(a[0]) as PackedScene).instantiate() as ShadowLevel
	var game := level.get_node_or_null("Game")
	if game:
		level.remove_child(game)
		game.free()
	root.add_child(level)
	for i in 3:
		await physics_frame
	var g := level.grid
	g.build_static()
	var step := int(a[1]) if a.size() > 1 else 4
	var sv := (load("res://game/scenes/gameplay/shadow_run/level/level_solver.tres") as Resource).duplicate()
	sv._grid = g
	g.prepare_variable_mask(level.azimuth_min, level.azimuth_max, level.elevation_min, level.elevation_max)
	sv._n = g.cell_count()
	sv._sched_cache.clear()
	sv._collect_hide_spots(level)
	var keys := level.auto_sun_keys
	var nk := keys.size()
	var survive: Array = []
	for k in nk:
		survive.append(sv._sweep_survivors(keys[k], keys[(k + 1) % nk]))
	var n := g.cell_count()
	var reached: Array = []
	for k in nk:
		var r := PackedByteArray(); r.resize(n); reached.append(r)
	var sc: Vector2i = sv._nearest_open(sv._sched_mask(keys[0]), g.cell_at(level.start.global_position), 2)
	print("start cell %s" % sc)
	var frontier := {Vector2i(0, g.index_of(sc)): true}
	var gl := g.cell_at(level.goal.global_position)
	var goal_hit := -1
	for depth in nk * 3:
		var nxt := {}
		for st: Vector2i in frontier:
			var k := st.x
			var budget: float = (level.auto_sun_hold_time + (level.auto_sun_first_hold_bonus if depth == 0 else 0.0)) * sv.run_speed
			var dist: Dictionary = sv._walk_dist(sv._sched_mask(keys[k]), sv._cell(st.y), budget)
			var nm: PackedByteArray = sv._sched_mask(keys[(k + 1) % nk])
			var rk: PackedByteArray = reached[k]   # packed arrays are values: write back below
			for c in dist:
				rk[c] = 1
				if (Vector2i(c % g.cols, c / g.cols) - gl).length() <= 2.0 and goal_hit < 0:
					goal_hit = depth
				if survive[k][c] and nm[c]:
					var ns := Vector2i((k + 1) % nk, c)
					nxt[ns] = true
			reached[k] = rk
		frontier = nxt
		if frontier.is_empty():
			break
	print("goal reached: %s" % ("hold %d" % goal_hit if goal_hit >= 0 else "NO"))
	for k in nk:
		var m: PackedByteArray = sv._sched_mask(keys[k])
		print("key %d az %.1f el %.1f" % [k, keys[k].x, keys[k].y])
		for y in range(0, g.rows, step):
			var row := ""
			for x in g.cols:
				var c := Vector2i(x, y)
				var i := g.index_of(c)
				if (c - sc).length() < 1.5: row += "S"
				elif (c - gl).length() < 1.5: row += "G"
				elif sv._hide[i]: row += "H"
				elif g.is_solid(c): row += "#"
				elif reached[k][i]: row += "s" if survive[k][i] else "R"
				elif m[i]: row += "o"
				else: row += "."
			print("%3d %5.1f |%s|" % [y, g.cell_center(Vector2i(0, y)).z, row])
	quit(0)
