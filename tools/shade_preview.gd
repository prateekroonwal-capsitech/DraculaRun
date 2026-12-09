extends SceneTree
## Prints a level's shade map at a few sun angles, fast (no solver). Blockout helper for tools/make_level.py.
## godot --headless --path . --script tools/shade_preview.gd -- res://…/LevelNN.tscn az1,az2,… el [row_step]
## Legend: S start, G goal, # solid, o shade (walkable), . sun, H hide spot, B lost bat, V villager path point.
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
	var step := int(a[3]) if a.size() > 3 else 2
	var marks := {}
	for n in level.find_children("*", "HideSpot", true, false):
		marks[g.cell_at((n as Node3D).global_position)] = "H"
	for n in level.find_children("*", "LostBat", true, false):
		marks[g.cell_at((n as Node3D).global_position)] = "B"
	var s := g.cell_at(level.start.global_position)
	var gl := g.cell_at(level.goal.global_position)
	for az_s in a[1].split(","):
		var az := float(az_s)
		var m := g.compute_walkable_for(SunRig.direction_from_angles(az, float(a[2])))
		print("az %d el %s  rows top = start end" % [int(az), a[2]])
		for y in range(0, g.rows, step):
			var row := ""
			for x in g.cols:
				var c := Vector2i(x, y)
				if (c - s).length() < 1.5: row += "S"
				elif (c - gl).length() < 1.5: row += "G"
				elif marks.has(c): row += marks[c]
				elif g.is_solid(c): row += "#"
				else: row += "o" if m[g.index_of(c)] != 0 else "."
			print("%3d %5.1f |%s|" % [y, g.cell_center(Vector2i(0, y)).z, row])
	quit(0)
