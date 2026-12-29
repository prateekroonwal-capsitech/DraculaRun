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
##   9. Capes: a save without them wears the violet one; drops of blood buy the others, once, and the choice is on disk at once.
##   10. A v3 save (moons and candles won capes): they stay his, for free, and his goals are not touched.
##   11. The Daily Challenge: from three levels on, a date pays its drops once (over midnight, with the clock set back).
## The player's real progress is snapshotted first and restored at the end (nothing saved).
##   godot --headless --path . res://game/scenes/test/LevelProgressTest.tscn

@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")

const OTHER_KEYS: Array[String] = [Wardrobe.WORN_KEY, Wardrobe.OWNED_KEY, Wardrobe.SPENT_KEY, DailyChallenge.SOLVED_KEY, "hunt_tonight", "hunt_candles", "capes_shown"]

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
	_check(_save.get_value(LevelProgress.BATS_KEY, []).size() == 1, "case 5: duplicate bat counted")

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
	var best := {"turns": 3, "par": 3, "bat": true, "seen": false, "ring": 49.0, "drops": 3}
	var worst := {"turns": 4, "par": 3, "bat": false, "seen": true, "ring": 50.0, "drops": 2}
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

	_check_capes()
	_check_old_capes()
	_check_daily()
	_check_sunrise()

	# 6. The order before 2026-12-28, stopped after any number of levels.
	var before: Array[String] = []
	for e in catalog.entries.slice(0, catalog.road_count()):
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

## 9. Capes.
func _check_capes() -> void:
	_clear_capes()
	_check(Wardrobe.worn(null) == Wardrobe.CAPES[0] and Wardrobe.worn(_save) == Wardrobe.CAPES[0], "case 9: a new save must wear the violet cape")
	_check(Wardrobe.purse(null) == 0 and Wardrobe.purse(_save) == 0 and not Wardrobe.can_buy(_save), "case 9: drops from nowhere")
	_check(Wardrobe.news(_save).text == "10 more drops: wine red cape", "case 9: the win sheet says '%s'" % Wardrobe.news(_save).text)
	_set_drops(3)   # 9 drops
	_check(Wardrobe.news(_save).text == "1 more drop: wine red cape" and not Wardrobe.buy(_save, Wardrobe.CAPES[1]) and not Wardrobe.is_owned(_save, Wardrobe.CAPES[1]), "case 9: 9 drops bought a cape for 10")
	_set_drops(4)
	_check(Wardrobe.can_buy(_save) and Wardrobe.news(_save).text == "Enough for the wine red cape!", "case 9: 12 drops are not enough for 10")
	_check(Wardrobe.buy(_save, Wardrobe.CAPES[1]) and Wardrobe.purse(_save) == 2 and Wardrobe.worn(_save).id == "wine", "case 9: the wine red cape is not bought and worn, %d drops left" % Wardrobe.purse(_save))
	_check(not Wardrobe.buy(_save, Wardrobe.CAPES[1]) and Wardrobe.purse(_save) == 2, "case 9: a cape was paid twice")
	_save.load_game()   # the numbers come back from the file as floats
	_check(Wardrobe.worn(_save).id == "wine" and Wardrobe.is_owned(_save, Wardrobe.CAPES[1]) and Wardrobe.purse(_save) == 2, "case 9: the cape was not saved")
	_set_drops(catalog.road_count())   # every drop on the road: exactly the first three capes
	_check(Wardrobe.buy(_save, Wardrobe.CAPES[2]) and Wardrobe.buy(_save, Wardrobe.CAPES[3]) and Wardrobe.purse(_save) == 0, "case 9: the levels' drops must buy exactly three capes, %d left" % Wardrobe.purse(_save))
	DailyChallenge.on = false
	_check(Wardrobe.news(_save).is_empty() and not DailyChallenge.is_open(_save, catalog), "case 9: the Daily Challenge is on hold, but something of it shows")
	DailyChallenge.on = true
	_check(not Wardrobe.buy(_save, Wardrobe.CAPES[4]) and Wardrobe.news(_save).text == "25 more drops: moon silver cape", "case 9: the silver cape without the Daily Challenge")
	_save.set_value(DailyChallenge.SOLVED_KEY, range(9).map(func(i: int) -> String: return "2027-01-0%d" % (i + 1)))
	_check(Wardrobe.buy(_save, Wardrobe.CAPES[4]) and Wardrobe.purse(_save) == 2 and Wardrobe.news(_save).is_empty() and not Wardrobe.can_buy(_save), "case 9: nine attics must buy the silver cape")
	Wardrobe.wear(_save, Wardrobe.CAPES[0])
	_check(Wardrobe.worn(_save).id == "violet", "case 9: the violet cape can't be put on again")

## 10. A v3 save.
func _check_old_capes() -> void:
	for c: Array in [[9, 0, []], [12, 0, ["wine"]], [20, 6, ["wine", "black"]], [45, 7, ["wine", "black", "gold", "silver"]]]:
		_clear_capes()
		_set_moons(c[0])
		_set_drops(5)
		_save.set_value(LevelProgress.GOALS_KEY, {"1": 5})
		_save.set_value("hunt_candles", range(c[1]).map(func(i: int) -> String: return "2026-12-%02d" % (i + 1)))
		_save.set_value("hunt_tonight", {"date": "2026-12-29", "level": "1", "rule": 1, "won": false})
		_save.set_value("capes_shown", 2)
		_save.set_value(LevelProgress.VERSION_KEY, 3)
		if not c[2].is_empty():
			_save.set_value(Wardrobe.WORN_KEY, c[2][-1])
		for twice in 2:
			LevelProgress.migrate(_save, catalog)
			var his := Wardrobe.CAPES.filter(func(cape: Dictionary) -> bool: return cape.drops > 0 and Wardrobe.is_owned(_save, cape)).map(func(cape: Dictionary) -> String: return cape.id)
			_check(his == c[2], "case 10: %d moons and %d candles must keep %s, not %s" % [c[0], c[1], c[2], his])
			_check(Wardrobe.purse(_save) == 15 and Wardrobe.worn(_save).id == ("violet" if c[2].is_empty() else c[2][-1]), "case 10: the old capes cost drops, or he wears another one")
		_check(LevelProgress.reached_goals(_save, "1") == 5, "case 10: the goals of a v3 save were changed")
		_check(_save.get_value("hunt_candles", null) == null and _save.get_value("hunt_tonight", null) == null, "case 10: the hunt is still in the save")

## 11. The Daily Challenge.
func _check_daily() -> void:
	_clear_capes()
	_check(DailyChallenge.drops(null) == 0 and not DailyChallenge.is_open(null, catalog) and not DailyChallenge.is_solved(null, "2026-12-31"), "case 11: no save, but a challenge")
	for c: Array in [[6, false], [9, true], [45, true]]:
		_set_moons(c[0])
		_check(DailyChallenge.is_open(_save, catalog) == c[1], "case 11: %d levels finished, the notice is wrong" % (c[0] / 3))
	_check(DailyChallenge.win(_save, "2026-12-31") and DailyChallenge.drops(_save) == 3, "case 11: a solved attic pays nothing")
	_save.load_game()
	_check(DailyChallenge.is_solved(_save, "2026-12-31") and not DailyChallenge.is_solved(_save, "2027-01-01"), "case 11: the wrong day is solved")
	_check(DailyChallenge.win(_save, "2027-01-01") and DailyChallenge.drops(_save) == 6, "case 11: the next day pays nothing")
	_check(not DailyChallenge.win(_save, "2026-12-31") and not DailyChallenge.win(_save, "2027-01-01") and DailyChallenge.drops(_save) == 6, "case 11: with the clock set back a day pays twice")

func _clear_capes() -> void:
	for key in OTHER_KEYS + [LevelProgress.DROPS_KEY]:
		_save.delete_value(key)

## Three drops in each of the first `levels` levels.
func _set_drops(levels: int) -> void:
	var drops := {}
	for i in levels:
		drops[catalog.get_entry(i).id] = LevelProgress.DROPS_PER_LEVEL
	_save.set_value(LevelProgress.DROPS_KEY, drops)

func _set_v1(stars: Dictionary, current: int, unlocked: int) -> void:
	_save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars = stars.duplicate()
		d.current_level = current
		d.unlocked_levels = unlocked
	)
	_save.delete_value(LevelProgress.VERSION_KEY)
	_save.delete_value(LevelProgress.UNLOCKED_KEY)

## 11. The sunrise run stands beside the road: its moons open it, never the level before it, and it is no level's next one.
func _check_sunrise() -> void:
	var road := catalog.road_count()
	var needs := catalog.get_entry(road).moons_needed
	_check(road == catalog.get_level_count() - 1 and needs == 15, "case 11: one level beside the road, for 15 moons")
	_set_v1({}, 1, 1)
	for i in road:
		LevelProgress.complete(_save, catalog, catalog.get_entry(i).id, 0, 0)
	_check(not LevelProgress.is_unlocked(_save, catalog, road) and LevelProgress.next_index(_save, catalog) == road - 1, "case 11: open without a moon")
	_check(not LevelProgress.can_skip(_save, catalog, catalog.get_entry(road - 1).id) and catalog.get_next_scene(catalog.get_entry(road - 1).scene_path) == "", "case 11: the last level leads on to it")
	_set_v1({}, 1, 1)
	LevelProgress.migrate(_save, catalog)
	_set_moons(needs - 1)
	_check(not LevelProgress.is_unlocked(_save, catalog, road), "case 11: open with one moon too few")
	_set_moons(needs)
	_check(LevelProgress.is_unlocked(_save, catalog, road), "case 11: closed with 15 moons")
	_check(LevelProgress.next_index(_save, catalog) == needs / 3, "case 11: the map must go on along the road first, not at %d" % LevelProgress.next_index(_save, catalog))

## `n` moons in all, three to a level from the first one on.
func _set_moons(n: int) -> void:
	_save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars.clear()
		for i in ceili(n / 3.0):
			d.level_stars[catalog.get_entry(i).id] = mini(3, n - i * 3)
	)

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
		"other": OTHER_KEYS.map(func(key: String) -> Variant: return _save.get_value(key, null)),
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
	for i in OTHER_KEYS.size():
		if s.other[i] == null:
			_save.delete_value(OTHER_KEYS[i])
		else:
			_save.set_value(OTHER_KEYS[i], s.other[i])
	for key in [LevelProgress.VERSION_KEY, LevelProgress.UNLOCKED_KEY]:
		var v: Variant = s.version if key == LevelProgress.VERSION_KEY else s.ids
		if v == null:
			_save.delete_value(key)
		else:
			_save.set_value(key, v)
	_save.save_game()
