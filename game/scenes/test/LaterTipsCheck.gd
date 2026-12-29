extends Node

## Coach tips (headless): "guard" near a guard (The Watchman) until he hides, "cross" by a narrow
## strip of sun (Rooftop Gaps), "hide_timer" once he is in a timed hiding spot (Village Edge)
## and leaves with him, "shadow_follow" near a guard (Lantern Lane). None of them shows before
## that. Every text of the coach fits the hint panel, in two lines at most.
##   godot --headless --path . res://game/scenes/test/LaterTipsCheck.tscn

const LEVELS := {"guard": "Intro05", "cross": "Level06", "hide_timer": "Level04", "shadow_follow": "Level08"}

var _failures: int = 0

func _ready() -> void:
	if not has_meta("is_driver"):   # the level replaces this scene: run from a copy under the root
		var driver := Node.new()
		driver.name = "LaterTipsDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	for tip: String in LEVELS:
		while scene.is_loading():
			await get_tree().process_frame
		scene.go_to("res://game/scenes/gameplay/shadow_run/levels/%s.tscn" % LEVELS[tip])
		var f := await _feature_of(LEVELS[tip])
		if f == null:
			_check(false, "%s started" % LEVELS[tip])
			continue
		await _until(func() -> bool: return not scene.is_loading(), 10.0)
		await _wait(0.3)   # a new act's card opens after the loading curtain, and pauses the game
		f.close_story_card()
		if tip == LEVELS.keys()[0]:
			_check_texts(f.hud._hint)
		_check(f.level.guide.has(tip), "%s guides \"%s\"" % [LEVELS[tip], tip])
		f.sensor.set_active(false)
		for v in f.villagers():
			v.set_active(false)
		var coach := TutorialCoach.new()   # a fresh coach: the saved "guide done" flag must not matter
		f.add_child(coach)
		coach.setup(f, PackedStringArray([tip, "key"]))
		await _wait(0.5)
		if tip != "cross" and tip != "guard":   # a strip or the guard may well be next to the start
			_check(coach.current_step() == "key", "%s: not shown at the start" % tip)
		match tip:
			"cross":
				_check(_stand_by_strip(f), "found a strip to cross")
			"hide_timer":
				f.dracula.global_position = f.hide_spots()[0].entry_position()
				await _wait(0.2)
				f.press_hide_button()
			"guard", "shadow_follow":
				f.dracula.global_position = f.villagers()[0].global_position + Vector3(0.0, 0.0, 3.0)
		_check(await _until(func() -> bool: return coach.current_step() == tip), "%s: shown when it matters" % tip)
		if tip == "hide_timer":
			f.press_hide_button()   # Leave
			_check(await _until(func() -> bool: return coach.current_step() != tip), "hide_timer: gone once he is out")
		elif tip == "guard":
			f.dracula.global_position = f.hide_spots()[0].entry_position()
			await _wait(0.2)
			f.press_hide_button()
			_check(await _until(func() -> bool: return coach.current_step() != tip), "guard: gone once he hides")
	print("LaterTipsCheck: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)

func _check_texts(label: Label) -> void:
	var room := (label.size.x - label.get_theme_stylebox("normal").get_minimum_size().x) / 1.08   # a phone's Noto Serif is 7% wider than Georgia
	var bad := PackedStringArray()
	for id: String in TutorialCoach.TEXT:
		var lines := (TutorialCoach.TEXT[id] as String).split("\n")
		if lines.size() > 2:
			bad.append(id)
		for l in lines:
			if label.get_theme_font("font").get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > room:
				bad.append("%s: %s" % [id, l])
	_check(bad.is_empty(), "every text fits the hint panel %s" % [bad if not bad.is_empty() else ""])

## Puts him on a cell by a narrow strip of sun, before shade he can't walk to.
func _stand_by_strip(f: ShadowRunFeature) -> bool:
	var g := f.level.grid
	var labels := g.walk_labels()
	for i in g.cell_count():
		if labels[i] < 0:
			continue
		var c := Vector2i(i % g.cols, i / g.cols)
		for n: Array in g._neighbours(c, g.is_walkable):
			if n[2] and labels[g.index_of(n[0])] != labels[i]:
				f.dracula.global_position = g.cell_center(c)
				return true
	return false

func _feature_of(level_name: String) -> ShadowRunFeature:
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if not (cs is ShadowLevel) or not cs.scene_file_path.contains(level_name):
			continue
		var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
		if f and f.is_story_card_open():
			f.close_story_card()
		if f and f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f and f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING:
			return f
	return null

func _until(cond: Callable, seconds: float = 4.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(ok: bool, what: String) -> void:
	print("  %s: %s" % [what, "ok" if ok else "FAILED"])
	if not ok:
		_failures += 1
