extends SceneTree
## Rough reachability map (turns need Dracula's 3-cell footprint shaded at both angles, like LevelSolver) for a level (blockout helper; LevelValidatorRunner is the real check).
## From the start, flood-fills shade at many sun angles and repeats while the reached area grows
## (assumes the sun can be turned freely while Dracula stands in reached shade; hops of up to
## 2 lit cells in a straight line). Prints: S start, G goal, R reached, o shade never reached,
## . never shaded, # solid, B bat, H hide spot.
## godot --headless --path . --script tools/reach_preview.gd -- res://…/LevelNN.tscn [row_step]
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
	var step := int(a[1]) if a.size() > 1 else 3
	# Sun angles on a grid (az step 5°, el step 5°); a turn moves to a neighbouring angle and
	# needs Dracula's cell shaded at both (the sun sweeps continuously).
	var azs: Array[float] = []
	var az := level.azimuth_min
	while az <= level.azimuth_max + 0.01:
		azs.append(az); az += 5.0
	var els: Array[float] = []
	var el := level.elevation_min
	while el <= level.elevation_max + 0.01:
		els.append(el); el += 5.0
	var na := azs.size(); var ne := els.size(); var n := g.cell_count()
	var masks: Array[PackedByteArray] = []
	for ai in na:
		for ei in ne:
			masks.append(g.compute_walkable_for(SunRig.direction_from_angles(azs[ai], els[ei])))
	var fps: Array[PackedByteArray] = []   # footprint: cell + left / right neighbours shaded (LevelSolver._footprint)
	for m in masks:
		var fp := PackedByteArray(); fp.resize(n)
		for i in n:
			var x := i % g.cols
			if x > 0 and x < g.cols - 1 and m[i] and m[i - 1] and m[i + 1]:
				fp[i] = 1
		fps.append(fp)
	var any := PackedByteArray(); any.resize(n)
	for m in masks:
		for i in n:
			any[i] |= m[i]
	var seen := PackedByteArray(); seen.resize(n * na * ne)
	var reached := PackedByteArray(); reached.resize(n)
	var s := g.cell_at(level.start.global_position)
	var a0 := 0
	var e0 := 0
	for ai in na:
		if absf(azs[ai] - level.sun_start_azimuth) < absf(azs[a0] - level.sun_start_azimuth): a0 = ai
	for ei in ne:
		if absf(els[ei] - level.sun_start_elevation) < absf(els[e0] - level.sun_start_elevation): e0 = ei
	var q := PackedInt32Array()
	var si := g.index_of(s)
	q.append((a0 * ne + e0) * n + si); seen[q[0]] = 1
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head := 0
	while head < q.size():
		var st := q[head]; head += 1
		var ang := st / n
		var ci := st % n
		reached[ci] = 1
		var m := masks[ang]
		var c := Vector2i(ci % g.cols, ci / g.cols)
		for d in dirs:
			for k in [1, 2]:   # k 2 = hop over 1 lit cell (max_hop_distance 1 m)
				var nc: Vector2i = c + d * k
				if nc.x < 0 or nc.y < 0 or nc.x >= g.cols or nc.y >= g.rows or g.is_solid(nc):
					break
				var ni := g.index_of(nc)
				if m[ni]:
					var ns := ang * n + ni
					if not seen[ns]:
						seen[ns] = 1; q.append(ns)
					break
		var ai2 := ang / ne
		var ei2 := ang % ne
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ta: int = ai2 + dd.x
			var te: int = ei2 + dd.y
			if ta < 0 or te < 0 or ta >= na or te >= ne:
				continue
			var tang := ta * ne + te
			if fps[ang][ci] and fps[tang][ci]:
				var ns2 := tang * n + ci
				if not seen[ns2]:
					seen[ns2] = 1; q.append(ns2)
	var marks := {}
	for nd in level.find_children("*", "HideSpot", true, false):
		marks[g.cell_at((nd as Node3D).global_position)] = "H"
	for nd in level.find_children("*", "LostBat", true, false):
		marks[g.cell_at((nd as Node3D).global_position)] = "B"
	var gl := g.cell_at(level.goal.global_position)
	var goal_hit := false
	for y in g.rows:
		for x in g.cols:
			var c := Vector2i(x, y)
			if (c - gl).length() <= 2.0 and reached[g.index_of(c)]:
				goal_hit = true
	print("goal reached: %s" % goal_hit)
	for y in range(0, g.rows, step):
		var row := ""
		for x in g.cols:
			var c := Vector2i(x, y)
			var i := g.index_of(c)
			if (c - s).length() < 1.5: row += "S"
			elif (c - gl).length() < 1.5: row += "G"
			elif marks.has(c): row += marks[c]
			elif g.is_solid(c): row += "#"
			elif reached[i]: row += "R"
			elif any[i]: row += "o"
			else: row += "."
		print("%3d %5.1f |%s|" % [y, g.cell_center(Vector2i(0, y)).z, row])
	quit(0)
