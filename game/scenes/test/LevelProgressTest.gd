extends Node

## Level progress test (headless): v1 → v2 save migration and id-based unlocks.
##   4. Three goals per level: which ones a run reaches; a goal once reached stays.
##   8. A v2 save (moons were one score): every moon stays, a bat found lights its own.
##   1. A v1 save that finished the old 4 levels (stage_1..stage_4, current_level 5) must
##      end with "1", "2", "3" and "village_watch" completed (old level 4 = Village Watch),
##      all four playable, and the tutorial levels, new to him, next.
##   2. A v1 save that had only reached the old level 4 (3 done, current 4, unlocked 4)
##      keeps Village Watch unlocked and Village Edge unlocked.
##   3. Fresh v2 progress: completing levels by id unlocks the next one in catalog order.
##   7. Drops of blood: a save from before them says 0, the best number is kept, per level.
##   6. A v2 save from before The Watchman and "intro_turn_the_sun" changed places (2026-12-28):
##      whatever was open stays open, and playing on always reaches the last level.
## The player's real progress is snapshotted first and restored at the end (nothing saved).
##   godot --headless --path . res://game/scenes/test/LevelProgressTest.tscn

@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")

var _logger: Node
var _save: SaveManager
var _failures: int = 0

func _ready() -> void:
	_run.call_deferred()

func _fail(msg: String) -> void:
	_failures += 1
	_logger.error("Progress: " + msg)

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func _run() -> void:
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	await get_tree().process_frame
	_logger = registry.get_service(&"logger") as Node
	_save = registry.get_service(&"save") as SaveManager
	var snapshot := _snapshot()

	# 1. Everything finished in v1.
	_set_v1({"stage_1": 3, "stage_2": 3, "stage_3": 3, "stage_4": 2}, 5, 5)
	LevelProgress.migrate(_save, catalog)
	_logger.info("Progress: v1 all done → %s" % _describe())
	for id in ["1", "2", "3", "village_watch"]:
		_check(LevelProgress.is_completed(_save, id), "case 1: %s should be completed" % id)
	_check(int(_save.progression_data.level_stars.get("village_watch", 0)) == 2, "case 1: Village Watch stars not carried over")
	_check(not LevelProgress.is_completed(_save, "village_edge"), "case 1: the new Village Edge must not be completed")
	# Everything completed stays playable, and so is the first new level after them (Rooftop Gaps).
	for id in ["1", "2", "3", "village_watch", "rooftop_gaps"]:
		_check(LevelProgress.is_unlocked(_save, catalog, _index(id)), "case 1: %s should be unlocked" % id)
	_check(not LevelProgress.is_unlocked(_save, catalog, _index("market_square")), "case 1: Market Square must wait for Rooftop Gaps")
	_check(not _has_stage_keys(), "case 1: stage_N keys left behind")
	_check(_save.get_level() == 1, "case 1: current_level should point at the first tutorial level, is %d" % _save.get_level())
	LevelProgress.migrate(_save, catalog)   # idempotent
	_check(LevelProgress.is_completed(_save, "village_watch") and not LevelProgress.is_completed(_save, "village_edge"), "case 1: second migrate changed data")

	# 2. Reached the old level 4 (Village Watch) but did not finish it.
	_set_v1({"stage_1": 3, "stage_2": 3, "stage_3": 3}, 4, 4)
	LevelProgress.migrate(_save, catalog)
	_logger.info("Progress: v1 at old level 4 → %s" % _describe())
	_check(LevelProgress.is_unlocked(_save, catalog, _index("rooftop_gaps")), "case 2: the level after 3 should be unlocked")
	_check(LevelProgress.is_unlocked(_save, catalog, _index("village_watch")), "case 2: Village Watch was unlocked in v1 and must stay unlocked")
	_check(not LevelProgress.is_completed(_save, "village_watch"), "case 2: Village Watch must not be completed")

	# 3. Fresh v2 progress.
	_set_v1({}, 1, 1)
	LevelProgress.migrate(_save, catalog)
	for i in range(1, catalog.get_level_count()):
		_check(not LevelProgress.is_unlocked(_save, catalog, i), "case 3: level %d should start locked" % (i + 1))
	var first := catalog.get_entry(0).id
	LevelProgress.complete(_save, catalog, first, 7, 0)
	_check(LevelProgress.is_unlocked(_save, catalog, 1), "case 3: completing level 1 must unlock level 2")
	_check(not LevelProgress.is_unlocked(_save, catalog, 2), "case 3: level 3 must still be locked")
	LevelProgress.complete(_save, catalog, first, 1, 0)
	_check(int(_save.progression_data.level_stars[first]) == 3, "case 3: moons must be kept")
	_logger.info("Progress: fresh → %s" % _describe())

	# 5. Lost bats: recorded once per level id.
	_save.set_value(LevelProgress.BATS_KEY, [])
	LevelProgress.record_bat(_save, "1")
	LevelProgress.record_bat(_save, "1")
	_check(LevelProgress.has_bat(_save, "1") and not LevelProgress.has_bat(_save, "2"), "case 5: bat for level 1 only")
	_check(LevelProgress.bat_count(_save) == 1, "case 5: duplicate bat counted")

	# 7. Drops of blood: 0 in a save from before them, then the most found in one run.
	_save.delete_value(LevelProgress.DROPS_KEY)
	_check(LevelProgress.best_drops(_save, "1") == 0, "case 7: an old save must start at 0 drops")
	LevelProgress.record_drops(_save, "1", 3)
	LevelProgress.record_drops(_save, "1", 2)
	_check(LevelProgress.best_drops(_save, "1") == 3, "case 7: a worse run must not replace 3 drops")
	_check(LevelProgress.best_drops(_save, "2") == 0, "case 7: drops of level 1 counted for level 2")
	LevelProgress.record_drops(_save, "1", 5)
	_check(LevelProgress.best_drops(_save, "1") == 5, "case 7: a better run must replace 3 drops")

	# 4. The goals of one run, for each kind of level.
	var best := {"turns": 3, "par": 3, "bat": true, "seen": false, "ring": 49.0, "held": false}
	var worst := {"turns": 4, "par": 3, "bat": false, "seen": true, "ring": 50.0, "held": true}
	for entry in catalog.entries:
		_check(entry.goals.size() == 3 and entry.goals[1] == LevelCatalogEntry.Goal.LOST_BAT, "case 4: %s has no three goals, the bat second" % entry.id)
		_check(LevelProgress.goals_of_run(entry.goals, best) == 7, "case 4: %s, a perfect run should reach all goals" % entry.id)
		_check(LevelProgress.goals_of_run(entry.goals, worst) == 0, "case 4: %s, the worst run should reach none" % entry.id)
	LevelProgress.complete(_save, catalog, first, 0, 0)
	_check(LevelProgress.reached_goals(_save, first) == 7, "case 4: a worse run took a goal away")
	LevelProgress.complete(_save, catalog, "1", 2, 0)
	LevelProgress.complete(_save, catalog, "1", 4, 0)
	_check(LevelProgress.reached_goals(_save, "1") == 6 and int(_save.progression_data.level_stars["1"]) == 2, "case 4: goals of two runs must add up")

	# 8. A v2 save: moons from the left, a bat found before lights the second one.
	_set_v1({"1": 3, "2": 1, "3": 1, "village_watch": 2}, 1, 1)
	_save.set_value(LevelProgress.BATS_KEY, ["2"])
	_save.delete_value(LevelProgress.GOALS_KEY)
	_save.set_value(LevelProgress.VERSION_KEY, 2)
	LevelProgress.migrate(_save, catalog)
	for c: Array in [["1", 7], ["2", 3], ["3", 1], ["village_watch", 3], ["village_edge", 0]]:
		_check(LevelProgress.reached_goals(_save, c[0]) == c[1], "case 8: %s should have goals %d, has %d" % [c[0], c[1], LevelProgress.reached_goals(_save, c[0])])

	# 6. The order before 2026-12-28, stopped after any number of levels.
	var before: Array[String] = []
	for e in catalog.entries:
		before.append(e.id)
	before[_index("intro_watchman")] = "intro_turn_the_sun"
	before[_index("intro_turn_the_sun")] = "intro_watchman"
	for n in before.size() + 1:
		var stars := {}
		for id in before.slice(0, n):
			stars[id] = 3
		_set_v1(stars, 1, 1)
		_save.set_value(LevelProgress.VERSION_KEY, LevelProgress.VERSION)
		_save.set_value(LevelProgress.UNLOCKED_KEY, before.slice(1, n + 1))   # as complete() wrote it
		for id in before.slice(0, n + 1):
			_check(LevelProgress.is_unlocked(_save, catalog, _index(id)), "case 6: %d done, %s was open and is locked now" % [n, id])
		for k in before.size() - n:
			var next := LevelProgress.next_index(_save, catalog)
			_check(LevelProgress.is_unlocked(_save, catalog, next), "case 6: %d done, the next level (%s) is locked" % [n, catalog.get_entry(next).id])
			LevelProgress.complete(_save, catalog, catalog.get_entry(next).id, 0, 0)   # without any goal
		_check(LevelProgress.completed_count(_save, catalog) == before.size(), "case 6: %d done, playing on does not reach the end" % n)

	# 9. Stuck: lost tries add up until the level is won; skipping opens the next level without a moon, and the map
	#    goes on with that one. The skipped level comes back when nothing else is left.
	_set_v1({}, 1, 1)
	var stuck: String = catalog.get_entry(0).id
	for n in 3:
		_check(LevelProgress.record_try(_save, stuck) == n + 1, "case 9: lost try %d not counted" % (n + 1))
	_check(LevelProgress.can_skip(_save, catalog, stuck), "case 9: the first level cannot be skipped")
	LevelProgress.skip(_save, catalog, stuck)
	_check(not LevelProgress.is_completed(_save, stuck) and LevelProgress.is_unlocked(_save, catalog, 1) and not LevelProgress.is_unlocked(_save, catalog, 2), "case 9: a skip opens exactly the next level")
	_check(LevelProgress.next_index(_save, catalog) == 1 and not LevelProgress.can_skip(_save, catalog, stuck), "case 9: the map goes on with the second level")
	for e in catalog.entries.slice(1):
		LevelProgress.complete(_save, catalog, e.id, 0, 0)
	_check(LevelProgress.next_index(_save, catalog) == 0, "case 9: the skipped level is left over")
	_check(not LevelProgress.can_skip(_save, catalog, catalog.entries[-1].id), "case 9: there is nothing after the last level")
	LevelProgress.complete(_save, catalog, stuck, 0, 0)
	_check(not Dictionary(_save.get_value(LevelProgress.TRIES_KEY, {})).has(stuck), "case 9: won, but the lost tries are still there")

	_restore(snapshot)
	if _failures == 0:
		_logger.info("Progress: PASS")
	else:
		_logger.error("Progress: FAIL (%d problem(s))" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _set_v1(stars: Dictionary, current: int, unlocked: int) -> void:
	_save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars = stars.duplicate()
		d.current_level = current
		d.unlocked_levels = unlocked
	)
	_save.delete_value(LevelProgress.VERSION_KEY)
	_save.delete_value(LevelProgress.UNLOCKED_KEY)

func _index(id: String) -> int:
	for i in catalog.get_level_count():
		if catalog.get_entry(i).id == id:
			return i
	return -1

func _has_stage_keys() -> bool:
	for k in _save.progression_data.level_stars:
		if str(k).begins_with("stage_"):
			return true
	return false

func _describe() -> String:
	var parts: Array[String] = []
	for i in catalog.get_level_count():
		var e := catalog.get_entry(i)
		parts.append("%d %s:%s%s" % [i + 1, e.id, "done" if LevelProgress.is_completed(_save, e.id) else "-",
			"" if LevelProgress.is_unlocked(_save, catalog, i) else "(locked)"])
	return ", ".join(parts)

func _snapshot() -> Dictionary:
	var d := _save.progression_data
	return {"stars": d.level_stars.duplicate(true), "current": d.current_level, "unlocked": d.unlocked_levels, "xp": d.xp,
		"version": _save.get_value(LevelProgress.VERSION_KEY, null), "ids": _save.get_value(LevelProgress.UNLOCKED_KEY, null),
		"bats": _save.get_value(LevelProgress.BATS_KEY, null), "goals": _save.get_value(LevelProgress.GOALS_KEY, null), "drops": _save.get_value(LevelProgress.DROPS_KEY, null)}

func _restore(s: Dictionary) -> void:
	_save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars = s.stars
		d.current_level = s.current
		d.unlocked_levels = s.unlocked
		d.xp = s.xp
	)
	if s.goals == null:
		_save.delete_value(LevelProgress.GOALS_KEY)
	else:
		_save.set_value(LevelProgress.GOALS_KEY, s.goals)
	if s.bats == null:
		_save.delete_value(LevelProgress.BATS_KEY)
	else:
		_save.set_value(LevelProgress.BATS_KEY, s.bats)
	if s.drops == null:
		_save.delete_value(LevelProgress.DROPS_KEY)
	else:
		_save.set_value(LevelProgress.DROPS_KEY, s.drops)
	for key in [LevelProgress.VERSION_KEY, LevelProgress.UNLOCKED_KEY]:
		var v: Variant = s.version if key == LevelProgress.VERSION_KEY else s.ids
		if v == null:
			_save.delete_value(key)
		else:
			_save.set_value(key, v)
	_save.save_game()
