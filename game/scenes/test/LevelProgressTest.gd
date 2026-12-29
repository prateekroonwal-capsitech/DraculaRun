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
##   9. Capes: a save from before them wears the violet one; 10, 20 and 35 moons win the others; the choice is on disk at once.
##   10. Tonight's Hunt: one a date, only in finished levels and only with a rule the level can be won under, one candle a date
##      (over midnight, with the clock set back), the seventh wins the silver cape.
## The player's real progress is snapshotted first and restored at the end (nothing saved).
##   godot --headless --path . res://game/scenes/test/LevelProgressTest.tscn

@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")

const OTHER_KEYS: Array[String] = [Wardrobe.WORN_KEY, Wardrobe.SHOWN_KEY, TonightsHunt.TONIGHT_KEY, TonightsHunt.CANDLES_KEY]

## Levels where the way to every key and to the crypt was found without any hiding spot (LevelSolver with all of them removed),
## with a gap between the guards on each watched stretch of it (PatrolCheck), 2026-12-29. A changed level needs that again.
## Not two_watchmen: the guards' gaps on the way to its Key4 were never checked, all the rest was fine.
const NO_HIDING_PROVEN: Array[String] = ["1", "2", "3", "rooftop_gaps", "market_square"]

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

	# 9. Capes. No key in the save = the violet cape, no other won, no mark on the wardrobe.
	for key in OTHER_KEYS:
		_save.delete_value(key)
	_check(Wardrobe.worn(null) == Wardrobe.CAPES[0] and Wardrobe.worn(_save) == Wardrobe.CAPES[0], "case 9: an old save must wear the violet cape")
	for c: Array in [[0, 1], [9, 1], [10, 2], [19, 2], [20, 3], [34, 3], [35, 4], [45, 4]]:
		_set_moons(c[0])
		_check(LevelProgress.total_moons(_save) == c[0], "case 9: %d moons counted as %d" % [c[0], LevelProgress.total_moons(_save)])
		var won := Wardrobe.won(_save).size()
		_check(won == c[1], "case 9: %d moons should win %d capes, not %d" % [c[0], c[1], won])
		_check(Wardrobe.has_new(_save) == (c[0] in [10, 20, 35]), "case 9: %d moons: the mark on the wardrobe is wrong" % c[0])
		Wardrobe.mark_shown(_save)
	for c: Array in [[4, 6, "4 more moons: wine red cape"], [8, 9, "1 more moon: wine red cape"], [9, 10, "New cape: wine red"], [10, 10, "10 more moons: opera black cape"], [33, 36, "New cape: old gold"]]:
		var news := _news(c[0], c[1])
		_check(news.text == c[2] and (news.picture != null) == c[2].begins_with("New"), "case 9: from %d to %d moons the win panel says '%s'" % [c[0], c[1], news.text])
	_check(_news(35, 36).is_empty(), "case 9: nothing left to win, but the win panel says something")
	Wardrobe.wear(_save, Wardrobe.CAPES[1])
	_save.load_game()
	_check(Wardrobe.worn(_save).id == "wine", "case 9: the chosen cape was not saved")

	_check_hunt()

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

## 10. Tonight's Hunt.
func _check_hunt() -> void:
	const FIRST := "2026-12-31"
	const NEXT := "2027-01-01"
	_check(TonightsHunt.candles(null) == 0 and TonightsHunt.in_level(null, "1").is_empty(), "case 10: no save, but a hunt")
	_check(TonightsHunt.candles(_save) == 0 and TonightsHunt.in_level(_save, "1").is_empty(), "case 10: an old save must have no hunt and no candle")
	_set_moons(6)   # two levels finished
	_check(TonightsHunt.tonight(_save, catalog, FIRST).is_empty(), "case 10: two finished levels, but a hunt")
	_set_moons(9)
	var first := TonightsHunt.tonight(_save, catalog, FIRST).duplicate()
	_check(not first.is_empty() and not first.won, "case 10: three finished levels, but no hunt")
	_set_moons(24)
	_save.load_game()   # the numbers come back from the file as floats
	var again := TonightsHunt.tonight(_save, catalog, FIRST)
	_check(again.level == first.level and int(again.rule) == first.rule, "case 10: the hunt changed during the day")
	# He starts it before midnight and wins after it: the candle is the first night's. The map then picks the next hunt.
	var running := TonightsHunt.in_level(_save, first.level)
	_check(not running.is_empty() and TonightsHunt.in_level(_save, "bell_gate").is_empty(), "case 10: the hunt is on in the wrong level")
	_check(TonightsHunt.win(_save, running) and TonightsHunt.candles(_save) == 1, "case 10: a hunt won over midnight lights no candle")
	_check(TonightsHunt.in_level(_save, first.level).is_empty(), "case 10: a hunt that is won is still on")
	var second := TonightsHunt.tonight(_save, catalog, NEXT)
	_check(second.date == NEXT and second.level != first.level and not second.won, "case 10: the next night has no new hunt")
	_check(TonightsHunt.win(_save, second) and TonightsHunt.candles(_save) == 2, "case 10: the second night lights no candle")
	# The clock set back, and forward again.
	for date: String in [FIRST, NEXT]:
		var back := TonightsHunt.tonight(_save, catalog, date)
		_check(back.won and TonightsHunt.in_level(_save, back.level).is_empty(), "case 10: %s can be hunted twice" % date)
		_check(not TonightsHunt.win(_save, back) and TonightsHunt.candles(_save) == 2, "case 10: %s lit a second candle" % date)
	# 60 dates each with a few, some and all levels finished, against the levels themselves.
	var winnable := {}
	for e in catalog.entries:
		winnable[e.id] = _winnable_rules(e)
		_check(not TonightsHunt.rules_for(e).is_empty(), "case 10: no rule for %s" % e.id)
	var day := int(Time.get_unix_time_from_datetime_string(FIRST) / 86400.0)
	var seen := {}
	for finished: int in [3, 8, catalog.get_level_count()]:
		_set_moons(finished * 3)
		for i in 60:
			var hunt := TonightsHunt.tonight(_save, catalog, Time.get_date_string_from_unix_time((day + i) * 86400))
			_check(LevelProgress.is_completed(_save, hunt.level), "case 10: %s is not finished" % hunt.level)
			_check(hunt.rule in winnable[hunt.level], "case 10: %s can't be won under rule %d" % [hunt.level, hunt.rule])
			seen[hunt.rule] = true
			seen[hunt.level] = true
	_check(seen.size() == TonightsHunt.Rule.size() + catalog.get_level_count(), "case 10: some level or rule never comes up: %s" % str(seen.keys()))
	# Each rule at its edge.
	for c: Array in [[TonightsHunt.Rule.FEWER_TURNS, {"turns": 3}, {"turns": 4}], [TonightsHunt.Rule.NOT_SEEN, {"seen": false}, {"seen": true}],
			[TonightsHunt.Rule.NO_HIDING, {"hid": false}, {"hid": true}], [TonightsHunt.Rule.RING_UNDER_QUARTER, {"ring": 24.9}, {"ring": 25.0}]]:
		var run := {"turns": 9, "par": 4, "seen": true, "hid": true, "ring": 99.0}   # breaks all of them
		_check(TonightsHunt.is_kept({"rule": float(c[0])}, run.merged(c[1], true)) and not TonightsHunt.is_kept({"rule": float(c[0])}, run.merged(c[2], true)),
			"case 10: rule %d is judged wrong at its edge" % c[0])
	# The seventh candle wins the silver cape; there is no eighth.
	_set_moons(45)
	for i in range(TonightsHunt.candles(_save), TonightsHunt.CANDLES):
		_check(Wardrobe.hunt_prize(_save).begins_with("%d more candle" % (TonightsHunt.CANDLES - i)) and Wardrobe.won(_save).size() == 4, "case 10: the silver cape at %d candles" % i)
		var before := Wardrobe.won(_save)
		TonightsHunt.win(_save, TonightsHunt.tonight(_save, catalog, "2027-02-%02d" % (i + 1)))
		_check(Wardrobe.news(_save, before).get("text", "") == ("New cape: moon silver" if i == TonightsHunt.CANDLES - 1 else ""), "case 10: the win panel at candle %d" % (i + 1))
	_check(Wardrobe.won(_save).size() == 5 and Wardrobe.has_new(_save), "case 10: seven candles don't win the silver cape")
	_check(not TonightsHunt.win(_save, TonightsHunt.tonight(_save, catalog, "2027-03-01")) and TonightsHunt.candles(_save) == TonightsHunt.CANDLES, "case 10: an eighth candle")

## The rules `entry` can be won under, read from the level itself, not from the catalog.
func _winnable_rules(entry: LevelCatalogEntry) -> Array[int]:
	var level := (load(entry.scene_path) as PackedScene).instantiate() as ShadowLevel
	var out: Array[int] = []
	if not level.auto_sun and level.min_sun_turns < level.par_sun_turns:
		out.append(TonightsHunt.Rule.FEWER_TURNS)
	if level.find_children("*", "VillagerController", true, false).is_empty():
		out.append(TonightsHunt.Rule.RING_UNDER_QUARTER)
	else:
		out.append(TonightsHunt.Rule.NOT_SEEN)
		if entry.id in NO_HIDING_PROVEN and not level.find_children("*", "HideSpot", true, false).is_empty():
			out.append(TonightsHunt.Rule.NO_HIDING)
	level.free()
	return out

## The win panel's cape line after a run that brings his moons from `from` to `to`.
func _news(from: int, to: int) -> Dictionary:
	_set_moons(from)
	var before := Wardrobe.won(_save)
	_set_moons(to)
	return Wardrobe.news(_save, before)

func _set_v1(stars: Dictionary, current: int, unlocked: int) -> void:
	_save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars = stars.duplicate()
		d.current_level = current
		d.unlocked_levels = unlocked
	)
	_save.delete_value(LevelProgress.VERSION_KEY)
	_save.delete_value(LevelProgress.UNLOCKED_KEY)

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
