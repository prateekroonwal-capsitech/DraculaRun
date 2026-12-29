extends Node3D

## Level validator. Run LevelValidatorRunner.tscn with F6, or headless:
##   godot --headless --path . res://game/scenes/gameplay/shadow_run/level/LevelValidatorRunner.tscn
## Add `-- --verbose=1` to print level 1's walkable map at a few sun azimuths (at the
## start elevation, or `--el=<deg>`)
## ('o' walkable shade, '.' sunlit, '#' solid, 'S' start, 'G' goal).
## A level PASSES when it is solvable, needs at least `min_sun_adjustments` sun
## adjustments (ShadowLevel export), is not trivial (one sun sweep from the start spot
## must not connect straight to the goal; hands-on tutorial levels may: that one turn is the
## lesson), and every needed sun angle has a comfortable
## window (≥ min_window_degrees on azimuth or elevation). The report lists one solution
## step by step. Levels with villagers also run `patrol_check` (PatrolCheck) on that
## solution: every watched chokepoint on the route needs a patrol gap and a reachable
## hiding spot. Debug tool only: never part of gameplay.
## Exit code 0 = all levels pass. Each level is loaded WITHOUT its gameplay shell
## ("Game" child is removed before it enters the tree), so nothing boots.

const LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/LevelCatalog.gd")

@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
@export_file("*.tscn") var level_scenes: PackedStringArray = PackedStringArray()
@export var solver: LevelSolver
## Villager patrol check, run on every level that has villagers (level/patrol_check.tres).
@export var patrol_check: PatrolCheck
@export var logger: Node
@export var quit_when_done: bool = true
@export var verbose_level: int = 0
## Run only this level number (0 = all). `--only=N`.
@export var only_level: int = 0
## Experiment: `--range=az_min,az_max,el_min,el_max` overrides the sun ranges of the level(s).
var range_override: PackedFloat32Array = PackedFloat32Array()
## Experiments: `--start=az,el`, `--set=Node/Path:x:z;…` (moves nodes), `--hide=Node/Path;…`.
var start_override: PackedFloat32Array = PackedFloat32Array()
var set_overrides: Dictionary = {}
var hide_overrides: PackedStringArray = PackedStringArray()
## `--help-out=res://.../levels/help`: also write the way through each level there (LevelHelp).
var help_out: String = ""
## Smallest acceptable tolerance window for each needed sun angle, degrees.
@export var min_window_degrees: float = 8.0
## Extra sun azimuths to dump (besides min / start / max) and the row step.
@export var dump_azimuths: PackedFloat32Array = PackedFloat32Array([0.0])
@export var dump_row_step: int = 2
## Elevation for the dump (NAN = the level's start elevation).
@export var dump_elevation: float = NAN

func _ready() -> void:
	var picked := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--verbose="):
			verbose_level = int(arg.trim_prefix("--verbose="))
		elif arg.begins_with("--az="):
			dump_azimuths = PackedFloat32Array(Array(arg.trim_prefix("--az=").split(",")).map(func(v): return float(v)))
		elif arg.begins_with("--el="):
			dump_elevation = float(arg.trim_prefix("--el="))
		elif arg.begins_with("--rows="):
			dump_row_step = int(arg.trim_prefix("--rows="))
		elif arg.begins_with("--level="):   # validate one scene that need not be in the catalog yet
			picked.append(arg.trim_prefix("--level="))
		elif arg.begins_with("--only="):
			only_level = int(arg.trim_prefix("--only="))
		elif arg.begins_with("--start="):
			start_override = PackedFloat32Array(Array(arg.trim_prefix("--start=").split(",")).map(func(v): return float(v)))
		elif arg.begins_with("--set="):
			# --set=Props/pillar_6:x:z (repeatable, ';'-separated) moves a node for layout experiments.
			for item in arg.trim_prefix("--set=").split(";"):
				var parts := item.split(":")
				set_overrides[parts[0]] = Vector2(float(parts[1]), float(parts[2]))
		elif arg.begins_with("--help-out="):
			help_out = arg.trim_prefix("--help-out=")
		elif arg.begins_with("--hide="):
			hide_overrides = arg.trim_prefix("--hide=").split(";")
		elif arg.begins_with("--range="):
			range_override = PackedFloat32Array(Array(arg.trim_prefix("--range=").split(",")).map(func(v): return float(v)))
	if not picked.is_empty():   # --level=… replaces the list
		level_scenes = picked
	if level_scenes.is_empty() and catalog != null:
		for entry in catalog.entries.slice(0, catalog.road_count()):   # the sunrise run has a moving light: SunriseCheck plays it
			if entry and entry.scene_path != "":
				level_scenes.append(entry.scene_path)
	_run.call_deferred()

func _run() -> void:
	var failed := 0
	for path in level_scenes:
		var level := (load(path) as PackedScene).instantiate() as ShadowLevel
		var game := level.get_node_or_null("Game")
		if game:
			level.remove_child(game)
			game.free()
		if only_level > 0 and level.level_number != only_level:
			level.free()
			continue
		if range_override.size() == 4:
			level.azimuth_min = range_override[0]
			level.azimuth_max = range_override[1]
			level.elevation_min = range_override[2]
			level.elevation_max = range_override[3]
		if start_override.size() == 2:
			level.sun_start_azimuth = start_override[0]
			level.sun_start_elevation = start_override[1]
		for node_path in set_overrides:
			var n := level.get_node_or_null(NodePath(node_path)) as Node3D
			if n:
				n.position = Vector3(set_overrides[node_path].x, n.position.y, set_overrides[node_path].y)
			else:
				logger.warn("no node %s" % node_path)
		for node_path in hide_overrides:
			var n := level.get_node_or_null(NodePath(node_path))
			if n:
				n.get_parent().remove_child(n)
				n.free()
		add_child(level)
		await get_tree().physics_frame
		await get_tree().physics_frame
		level.grid.build_static()
		var t0 := Time.get_ticks_msec()
		var r := solver.solve_schedule(level) if level.auto_sun else solver.solve(level)
		# Keys: all of them, then the goal; that count is the level's real minimum.
		var keys := level.find_children("*", "CryptKey", true, false)
		if not keys.is_empty() and r.solvable:
			var n := solver.key_adjustments(level, keys)
			logger.info("  %d keys, then the crypt: %s (crypt alone: %d)" % [keys.size(), "%d sun moves" % n if n >= 0 else "UNREACHABLE", r.adjustments])
			r.solvable = n >= 0
			r.adjustments = n
			if n > 0:
				r.trivial = ""   # the crypt alone may need no turn, but the keys do
				r.needs_sun = true
		if help_out != "" and r.solvable:
			_write_help(level, r, keys, path)
		# Drops of blood: the same number in every level of the game, each one within reach (and the crypt after it, see turns_to).
		var drops := level.find_children("*", "BloodDrop", true, false)
		var drops_ok := drops.size() == LevelProgress.DROPS_PER_LEVEL or not catalog.entries.any(func(e: LevelCatalogEntry) -> bool: return e.scene_path == path)
		if r.solvable:
			var turns: Array[int] = _drops_by_schedule(level, drops) if level.auto_sun else solver.turns_to(level, drops)
			drops_ok = drops_ok and not turns.has(-1)
			logger.info("  %d drops of blood, sun moves to each: %s (-1 = UNREACHABLE)" % [drops.size(), str(turns)])
		var narrowest := INF
		for w in r.windows:
			narrowest = minf(narrowest, maxf(w.azimuth_span, w.elevation_span) + 2.0 * solver.slack_steps * solver.angle_step)   # the solver already leaves this slack
		var comfortable: bool = narrowest >= min_window_degrees
		# A first lesson may need no sun turn at all: par_sun_turns = 0 says so on purpose.
		var lesson := level.par_sun_turns == 0 and not level.auto_sun
		var ok: bool = r.solvable and (r.needs_sun or lesson) and (String(r.trivial) == "" or not level.guide.is_empty() or lesson) 			and (r.adjustments >= level.min_sun_adjustments or lesson) and (comfortable or level.auto_sun) \
			and (level.auto_sun or level.par_sun_turns >= r.adjustments) \
			and (level.auto_sun or level.par_sun_turns == 0 or level.min_sun_turns == r.adjustments) and drops_ok
		# Lost bats: start → bat and bat → goal must both be solvable (sun moves allowed).
		for bat in level.find_children("*", "LostBat", true, false):
			if bat is CryptKey or bat is BloodDrop or not (bat as Node3D).is_visible_in_tree():
				continue
			var bp := (bat as Node3D).global_position
			solver.goal_override = bp
			var r_to := solver.solve_schedule(level) if level.auto_sun else solver.solve(level)
			solver.goal_override = Vector3.INF
			solver.start_override = bp
			var r_from := solver.solve_schedule(level) if level.auto_sun else solver.solve(level)
			solver.start_override = Vector3.INF
			var bat_ok: bool = r_to.solvable and r_from.solvable
			logger.info("  lost bat %s at (%.1f, %.1f): start→bat %s, bat→goal %s" % [level.get_path_to(bat), bp.x, bp.z,
				"ok (%d sun moves)" % r_to.adjustments if r_to.solvable else "UNREACHABLE", "ok" if r_from.solvable else "UNREACHABLE"])
			ok = ok and bat_ok
		var patrol_lines: Array[String] = []
		if patrol_check and r.solvable:
			var pc := patrol_check.check(level, r, solver)
			if not (pc.lines as Array).has("no villagers"):
				patrol_lines.assign(pc.lines)
				ok = ok and pc.ok
		if not ok:
			failed += 1
		logger.info("%s Level %d '%s': solvable=%s min_sun_adjustments=%d (need >= %d) trivial=%s narrowest_window=%.1f° (%d angles, %d ms) %s" % [
			"PASS" if ok else "FAIL", level.level_number, level.level_title, str(r.solvable), r.adjustments,
			level.min_sun_adjustments, String(r.trivial) if String(r.trivial) != "" else "no",
			narrowest if r.solvable else 0.0, r.angles, Time.get_ticks_msec() - t0, r.error])
		logger.info("  start: az %.1f° el %.1f°, Dracula on cell %s" % [level.sun_start_azimuth, level.sun_start_elevation, str(r.get("start_cell", ""))])
		if not level.auto_sun:
			logger.info("  par_sun_turns=%d min_sun_turns=%d (solver minimum %d)%s%s" % [level.par_sun_turns, level.min_sun_turns, r.adjustments,
				"" if level.par_sun_turns >= r.adjustments else "  ← par below the minimum: set it to %d" % r.adjustments,
				"" if level.par_sun_turns == 0 or level.min_sun_turns == r.adjustments else "  ← min_turns in level_maps.py must be %d" % r.adjustments])
		for i in (r.steps as Array).size():
			logger.info("  %d. %s" % [i + 1, r.steps[i]])
		for line in patrol_lines:
			logger.info("  patrol: %s" % line)
		if level.level_number == verbose_level:
			_dump(level)
		level.queue_free()
		await get_tree().physics_frame
	if failed == 0:
		logger.info("LevelValidator: all %d levels PASS" % level_scenes.size())
	else:
		logger.error("LevelValidator: %d of %d levels FAILED" % [failed, level_scenes.size()])
	if quit_when_done:
		get_tree().quit(1 if failed > 0 else 0)

## Auto sun: holds until he has each drop, -1 = never. From the drop he goes on at the stop of the sun where he got it,
## so the way to the crypt is solved with the schedule turned to that stop.
func _write_help(level: ShadowLevel, r: Dictionary, keys: Array, path: String) -> void:
	var help := LevelHelp.new()
	if level.auto_sun:
		for i in range(0, (r.plan as Array).size(), 2):   # move, sun, move, sun, ..., the last move
			var move: Dictionary = r.plan[i]
			help.add(level.grid.cell_center(move.cell), PackedVector2Array(), move.has("hide"), r.plan[i + 1].key if i + 1 < r.plan.size() else -1)
	else:
		for step in solver.whole_way(level, keys):
			help.add(level.grid.cell_center(step.cell), step.suns, step.hide)
	if help.spots.is_empty():
		logger.error("  no way for the help in %s" % path)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(help_out))
	var err := ResourceSaver.save(help, help_out.path_join(path.get_file().get_basename() + ".tres"))
	logger.info("  help: %d spots, %d with a sun turn%s" % [help.spots.size(), Array(help.suns).filter(func(w: PackedVector2Array) -> bool: return not w.is_empty()).size(),
		"" if err == OK else ", NOT SAVED (%d)" % err])

func _drops_by_schedule(level: ShadowLevel, drops: Array) -> Array[int]:
	var out: Array[int] = []
	var stops := level.auto_sun_keys
	for drop: Node3D in drops:
		solver.goal_override = drop.global_position
		var there := solver.solve_schedule(level)
		solver.goal_override = Vector3.INF
		if there.solvable:
			var at: int = there.adjustments % stops.size()
			level.auto_sun_keys = stops.slice(at) + stops.slice(0, at)
			solver.start_override = drop.global_position
			there.solvable = solver.solve_schedule(level).solvable
			solver.start_override = Vector3.INF
			level.auto_sun_keys = stops
		out.append(there.adjustments if there.solvable else -1)
	return out

func _dump(level: ShadowLevel) -> void:
	var g := level.grid
	var s := g.cell_at(level.start.global_position)
	var gl := g.cell_at(level.goal.global_position)
	var el := level.sun_start_elevation if is_nan(dump_elevation) else dump_elevation
	var azs: Array = [level.azimuth_min, level.sun_start_azimuth, level.azimuth_max]
	azs.append_array(Array(dump_azimuths))
	for az in azs:
		var m := g.compute_walkable_for(SunRig.direction_from_angles(az, el))
		logger.info("  az %d el %d  (rows: start z at top, every %d row(s); cols: x left→right)" % [int(az), int(el), dump_row_step])
		for y in range(0, g.rows, maxi(1, dump_row_step)):
			var row := ""
			for x in g.cols:
				var c := Vector2i(x, y)
				if (c - s).length() < 1.5:
					row += "S"
				elif (c - gl).length() < 1.5:
					row += "G"
				elif g.is_solid(c):
					row += "#"
				else:
					row += "o" if m[g.index_of(c)] != 0 else "."
			logger.info("  %3d |%s|" % [y, row])
