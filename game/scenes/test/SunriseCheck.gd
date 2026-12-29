extends "res://game/scenes/test/FeedbackCheck.gd"
## The sunrise run, played with the stick (the validator can't solve a moving light). Four players:
##   runner: never stops and wins, burnt less than half, in 30 to 60 s, and sees the light behind him most of the time;
##   careful: slower, and stops at every fence for a moment: wins too;
##   moons: takes the three drops and the bat on his way: all three moons in one run;
##   still: does not run: the light reaches him, not at once, and he burns.
##   godot --headless --path . --fixed-fps 60 res://game/scenes/test/SunriseCheck.tscn [-- --player=runner]

const LEVEL := "Sunrise"

var _most := 0.0
var _nearest := INF
var _in_sight := 0.0
var _hold := true
var _path: Array = []
var _to := Vector3.INF

## With --fixed-fps the light would be over him before the loading screen is down: it waits until he can be steered.
func _process(delta: float) -> void:
	super(delta)
	var f := get_tree().current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if _hold and get_tree().current_scene else null
	if f:
		f._auto_sun_clock = 0.0

func _run() -> void:
	RenderScaler._calibrated = true
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--player="):
			only = a.get_slice("=", 1)
	for player: String in ["runner", "careful", "moons", "still"]:
		if only in ["", player]:
			_hold = true
			var f := await _open(registry.get_service(&"scene") as SceneManager, LEVEL)
			_hold = false
			_most = 0.0
			_nearest = INF
			_in_sight = 0.0
			await _play(f, player)
	print("SunriseCheck %s: %s" % [only, "PASS" if _bad == 0 else "FAIL (%d)" % _bad])
	get_tree().quit(1 if _bad > 0 else 0)

## The way is searched once, not in every frame (the road is long).
func _way(f: ShadowRunFeature, goal: Vector3, last: Vector2) -> Vector2:
	var g := f.level.grid
	var here := g.cell_at(f.dracula.global_position)
	if goal != _to or _path.is_empty():
		_to = goal
		_path = g.find_path(g.nearest_walkable(here, 1), g.nearest_walkable(g.cell_at(goal), 4)).cells
	while _path.size() > 1 and (_path[0] - here).length() < 3.0:
		_path.remove_at(0)
	var to := g.cell_center(_path[0]) - f.dracula.global_position
	return Vector2(to.x, to.z).normalized() if to.length() > 0.2 else last

func _play(f: ShadowRunFeature, player: String) -> void:
	_path = []
	var from := _clock
	var over := func() -> bool:
		_most = maxf(_most, f.sensor.exposure)
		_nearest = minf(_nearest, f._light_edge - f.dracula.global_position.z)
		if f.run_camera.is_position_in_frustum(Vector3(f.dracula.global_position.x, 0.0, f._light_edge)):
			_in_sight += get_process_delta_time()
		return f.state != ShadowRunFeature.LevelState.PLAYING
	var goal: Vector3 = f.level.goal.global_position
	match player:
		"still":
			while not over.call() and _clock - from < 60.0:
				await get_tree().process_frame
		"runner":
			await _thumb(150.0, f, goal, over)
		"careful":   # walks 3 s, looks round for 0.8 s
			while not over.call() and _clock - from < 200.0:
				await _thumb(3.0, f, goal, over)
				var stop := _clock
				while _clock - stop < 0.8 and not over.call():
					await get_tree().process_frame
		"moons":
			var things: Array[Node3D] = [f.level.find_child("LostBat*", true, false) as Node3D]
			for drop in f._drops:
				things.append(drop)
			things = things.filter(func(n: Node3D) -> bool: return n != null)
			_check(things.size() == 4, "three drops and a bat stand on the road (%d)" % things.size())
			things.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.z > b.global_position.z)
			for thing in things:
				var at := thing.global_position
				await _thumb(60.0, f, at, func() -> bool:
					return over.call() or Vector2(f.dracula.global_position.x - at.x, f.dracula.global_position.z - at.z).length() < 0.45)
			await _thumb(150.0, f, goal, over)
	var took := _clock - from
	var won := f.state == ShadowRunFeature.LevelState.WON
	var run := f._run_so_far()
	print("%s: %s after %.1f s, ring at most %.0f %%, the light came as near as %.1f m, %d drops, bat %s, he stands at %v" % [
			player, "home" if won else "burnt" if f.state != ShadowRunFeature.LevelState.PLAYING else "still running", took, _most, _nearest, run.drops, run.bat, f.dracula.global_position])
	match player:
		"still":
			_check(not won and f.state != ShadowRunFeature.LevelState.PLAYING and took > 6.0 and took < 40.0, "who does not run burns, but not at once")
		"runner":
			_check(won and took > 30.0 and took < 60.0, "who runs gets home, in 30 to 60 s")
			_check(_in_sight > 0.6 * took, "the light is in sight behind him (%.0f of %.0f s)" % [_in_sight, took])
			_check(_most < 50.0, "burnt less than half")
		"careful":
			_check(won, "who looks round now and then gets home too")
		"moons":
			_check(won and LevelProgress.goals_of_run(f._goals, run) == 7, "all three moons in one run")
