class_name LevelProgress
extends RefCounted

## LevelProgress — level completion and unlocks, saved by catalog ID (LevelCatalogEntry.id),
## never by position, so levels can be inserted or reordered without breaking saves.
## Static helpers over the injected SaveManager (no state of its own):
##   * completions: ProgressionData.level_stars[id] = moons, 0 to 3 (having the key = completed)
##   * extra unlocks: SaveManager value UNLOCKED_KEY (Array of ids)
##   * ProgressionData.current_level / unlocked_levels are kept as summary counters for
##     older readers (first unfinished position + 1 / highest unlocked position + 1).
## A level is unlocked when it is the first one, completed, listed in UNLOCKED_KEY, or the
## level before it is completed.
##
## Migration (v1 → v2): v1 saved position keys ("stage_N" in level_stars, plus the
## current_level / unlocked_levels counters) for the order in LevelCatalog.legacy_v1_order.
## migrate() maps every v1 position to its id once, then stamps VERSION_KEY.
## v2 → v3: moons were one score (sun turns); now each one is a goal of its own (GOALS_KEY). Old moons stay.
## v3 → v4: drops of blood buy the capes, not moons and candles (Wardrobe.keep_old()).

const VERSION_KEY := "level_progress_version"
const UNLOCKED_KEY := "unlocked_level_ids"
const VERSION := 4

## Idempotent: brings an older save up to date, once. Call before reading progress.
static func migrate(save: SaveManager, catalog: LevelCatalog) -> void:
	if save == null or catalog == null or save.progression_data == null:
		return
	var version := int(save.get_value(VERSION_KEY, 1))
	if version >= VERSION:
		return
	if version < 2:
		_positions_to_ids(save, catalog)
	if version < 3:
		var goals := {}
		for id in save.progression_data.level_stars:   # old moons count from the left; a bat found lights the second one
			goals[id] = (1 << clampi(int(save.progression_data.level_stars[id]), 0, 3)) - 1 | (2 if has_bat(save, id) else 0)
		save.set_value(GOALS_KEY, goals)
	Wardrobe.keep_old(save)
	save.set_value(VERSION_KEY, VERSION)
	save.save_game()

static func _positions_to_ids(save: SaveManager, catalog: LevelCatalog) -> void:
	var old_order := catalog.legacy_v1_order
	var unlocked: Array = Array(save.get_value(UNLOCKED_KEY, []))
	save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		var stars := {}
		for key in d.level_stars.keys():
			var k := str(key)
			if k.begins_with("stage_") and k.trim_prefix("stage_").is_valid_int():
				var pos := k.trim_prefix("stage_").to_int()
				if pos >= 1 and pos <= old_order.size():
					stars[old_order[pos - 1]] = maxi(int(stars.get(old_order[pos - 1], 0)), int(d.level_stars[key]))
				d.level_stars.erase(key)
			else:
				stars[k] = d.level_stars[key]
		# v1 treated every position below current_level as completed.
		for pos in range(1, mini(d.current_level, old_order.size() + 1)):
			if not stars.has(old_order[pos - 1]):
				stars[old_order[pos - 1]] = 3
		var highest := maxi(d.unlocked_levels, d.current_level)
		if highest <= 1 and stars.is_empty():
			highest = 0   # a new save: nothing to carry over (v1's first level is not the first any more)
		for pos in range(1, mini(highest, old_order.size()) + 1):
			if not unlocked.has(old_order[pos - 1]):
				unlocked.append(old_order[pos - 1])
		for id in stars:
			d.level_stars[id] = stars[id]
	)
	save.set_value(UNLOCKED_KEY, unlocked)
	_refresh_counters(save, catalog)

static func is_completed(save: SaveManager, id: String) -> bool:
	return save != null and save.progression_data != null and save.progression_data.level_stars.has(id)

static func is_unlocked(save: SaveManager, catalog: LevelCatalog, index: int) -> bool:
	var entry := catalog.get_entry(index)
	if entry == null:
		return false
	if index == 0 or save == null:
		return index == 0
	if is_completed(save, entry.id) or Array(save.get_value(UNLOCKED_KEY, [])).has(entry.id):
		return true
	if entry.moons_needed > 0:
		return total_moons(save) >= entry.moons_needed
	var prev := catalog.get_entry(index - 1)
	return prev != null and is_completed(save, prev.id)

static func completed_count(save: SaveManager, catalog: LevelCatalog) -> int:
	var n := 0
	for entry in catalog.entries:
		if entry and is_completed(save, entry.id):
			n += 1
	return n

## Index of the first level not completed yet (the one to play next), a skipped one only when nothing else is left;
## then one beside the road that is open; the last level on it when everything is done.
static func next_index(save: SaveManager, catalog: LevelCatalog) -> int:
	var road := catalog.road_count()
	for skipped_too: bool in [false, true]:
		for i in road:
			if not is_completed(save, catalog.get_entry(i).id) and (skipped_too or i + 1 == road or not is_unlocked(save, catalog, i + 1)):
				return i
	for i in range(road, catalog.get_level_count()):
		if is_unlocked(save, catalog, i) and not is_completed(save, catalog.get_entry(i).id):
			return i
	return maxi(0, road - 1)

## Lost bats (one optional collectible per level): ids of levels whose bat was found.
const BATS_KEY := "lost_bats"

static func has_bat(save: SaveManager, id: String) -> bool:
	return save != null and Array(save.get_value(BATS_KEY, [])).has(id)

## Record level `id`'s bat as found (call when the level is completed with it).
static func record_bat(save: SaveManager, id: String) -> void:
	if save == null or has_bat(save, id):
		return
	var found: Array = Array(save.get_value(BATS_KEY, []))
	found.append(id)
	save.set_value(BATS_KEY, found)

## Drops of blood (optional, DROPS_PER_LEVEL in each level): level id -> the most found in one run. Saves from before them: 0.
const DROPS_KEY := "blood_drops"
const DROPS_PER_LEVEL := 3

static func best_drops(save: SaveManager, id: String) -> int:
	return int(save.get_value(DROPS_KEY, {}).get(id, 0)) if save else 0

## The best run of every level together: they buy his capes (Wardrobe.purse()).
static func total_drops(save: SaveManager) -> int:
	var n := 0
	for found in save.get_value(DROPS_KEY, {}).values() if save else []:
		n += int(found)
	return n

## Level `id` completed with `found` drops: only a better number replaces the old one.
static func record_drops(save: SaveManager, id: String, found: int) -> void:
	if save == null or found <= best_drops(save, id):
		return
	var best: Dictionary = save.get_value(DROPS_KEY, {}).duplicate()
	best[id] = found
	save.set_value(DROPS_KEY, best)

## Three goals per level (LevelCatalogEntry.goals), a moon each: level id -> bits, bit i = goals[i]. A goal once reached stays, over any number of runs.
const GOALS_KEY := "level_goals"

static func reached_goals(save: SaveManager, id: String) -> int:
	return int(save.get_value(GOALS_KEY, {}).get(id, 0)) if save else 0

static func moons(bits: int) -> int:
	return (bits & 1) + (bits >> 1 & 1) + (bits >> 2 & 1)

## The moons of all levels together.
static func total_moons(save: SaveManager) -> int:
	var n := 0
	if save and save.progression_data:
		for id in save.progression_data.level_stars:
			n += int(save.progression_data.level_stars[id])
	return n

## Which goals a won run reached. run = {turns, par, bat, seen, ring (worst burn, 0..100)}.
static func goals_of_run(goals: Array, run: Dictionary) -> int:
	var bits := 0
	for i in goals.size():
		var done := false
		match goals[i]:
			LevelCatalogEntry.Goal.FEW_TURNS: done = run.turns <= run.par
			LevelCatalogEntry.Goal.LOST_BAT: done = run.bat
			LevelCatalogEntry.Goal.NOT_SEEN: done = not run.seen
			LevelCatalogEntry.Goal.RING_UNDER_HALF: done = run.ring < 50.0
			LevelCatalogEntry.Goal.ALL_DROPS: done = run.drops == DROPS_PER_LEVEL
		if done:
			bits |= 1 << i
	return bits

## Level `id` won: adds the goals of this run (bits), unlocks the next level, adds XP. No goal is needed to go on.
static func complete(save: SaveManager, catalog: LevelCatalog, id: String, goals: int = 7, xp_reward: int = 150) -> void:
	if save == null or save.progression_data == null:
		return
	migrate(save, catalog)
	var all: Dictionary = save.get_value(GOALS_KEY, {}).duplicate()
	all[id] = reached_goals(save, id) | goals
	save.set_value(GOALS_KEY, all)
	save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars[id] = moons(all[id])
		d.xp += xp_reward
	)
	var tries: Dictionary = save.get_value(TRIES_KEY, {}).duplicate()
	if tries.erase(id):
		save.set_value(TRIES_KEY, tries)
	var idx := _index_of(catalog, id)
	var next := catalog.get_entry(idx + 1) if idx >= 0 else null
	if next and next.moons_needed == 0:
		var unlocked: Array = Array(save.get_value(UNLOCKED_KEY, []))
		if not unlocked.has(next.id):
			unlocked.append(next.id)
			save.set_value(UNLOCKED_KEY, unlocked)
	_refresh_counters(save, catalog)

## Lost tries in a row per level (gone once it is won): after a few of them the Game Over sheet offers help.
const TRIES_KEY := "lost_tries"

static func record_try(save: SaveManager, id: String) -> int:
	if save == null or id == "":
		return 0
	var tries: Dictionary = save.get_value(TRIES_KEY, {}).duplicate()
	tries[id] = int(tries.get(id, 0)) + 1
	save.set_value(TRIES_KEY, tries)
	save.save_game()
	return tries[id]

## Skipping opens the next level; this one stays open, without a moon. No level after it, or that one is open already: nothing to skip.
static func can_skip(save: SaveManager, catalog: LevelCatalog, id: String) -> bool:
	var next := catalog.get_entry(_index_of(catalog, id) + 1) if save and _index_of(catalog, id) >= 0 else null
	return next != null and next.moons_needed == 0 and not is_unlocked(save, catalog, _index_of(catalog, next.id))

static func skip(save: SaveManager, catalog: LevelCatalog, id: String) -> void:
	if not can_skip(save, catalog, id):
		return
	save.set_value(UNLOCKED_KEY, Array(save.get_value(UNLOCKED_KEY, [])) + [catalog.get_entry(_index_of(catalog, id) + 1).id])
	_refresh_counters(save, catalog)
	save.save_game()

static func _index_of(catalog: LevelCatalog, id: String) -> int:
	for i in catalog.get_level_count():
		if catalog.get_entry(i) and catalog.get_entry(i).id == id:
			return i
	return -1

## Keeps current_level / unlocked_levels meaningful for code that still reads them.
static func _refresh_counters(save: SaveManager, catalog: LevelCatalog) -> void:
	var first_open := catalog.get_level_count() + 1
	var highest_unlocked := 1
	for i in catalog.get_level_count():
		var entry := catalog.get_entry(i)
		if entry == null:
			continue
		if first_open > catalog.get_level_count() and not is_completed(save, entry.id):
			first_open = i + 1
		if is_unlocked(save, catalog, i):
			highest_unlocked = i + 1
	save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.current_level = first_open
		d.unlocked_levels = highest_unlocked
	)
