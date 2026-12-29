class_name LevelProgress
extends RefCounted

## LevelProgress — level completion and unlocks, saved by catalog ID (LevelCatalogEntry.id),
## never by position, so levels can be inserted or reordered without breaking saves.
## Static helpers over the injected SaveManager (no state of its own):
##   * completions: ProgressionData.level_stars[id] = stars
##   * extra unlocks: SaveManager value UNLOCKED_KEY (Array of ids)
##   * ProgressionData.current_level / unlocked_levels are kept as summary counters for
##     older readers (first unfinished position + 1 / highest unlocked position + 1).
## A level is unlocked when it is the first one, completed, listed in UNLOCKED_KEY, or the
## level before it is completed.
##
## Migration (v1 → v2): v1 saved position keys ("stage_N" in level_stars, plus the
## current_level / unlocked_levels counters) for the order in LevelCatalog.legacy_v1_order.
## migrate() maps every v1 position to its id once, then stamps VERSION_KEY.

const VERSION_KEY := "level_progress_version"
const UNLOCKED_KEY := "unlocked_level_ids"
const VERSION := 2

## Idempotent: converts a v1 (position-based) save to ids, once. Call before reading progress.
static func migrate(save: SaveManager, catalog: LevelCatalog) -> void:
	if save == null or catalog == null or save.progression_data == null:
		return
	if int(save.get_value(VERSION_KEY, 1)) >= VERSION:
		return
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
	save.set_value(VERSION_KEY, VERSION)
	save.save_game()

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
	var prev := catalog.get_entry(index - 1)
	return prev != null and is_completed(save, prev.id)

static func completed_count(save: SaveManager, catalog: LevelCatalog) -> int:
	var n := 0
	for entry in catalog.entries:
		if entry and is_completed(save, entry.id):
			n += 1
	return n

## Index of the first level not completed yet (the one to play next); the last level when
## everything is done.
static func next_index(save: SaveManager, catalog: LevelCatalog) -> int:
	for i in catalog.get_level_count():
		var entry := catalog.get_entry(i)
		if entry and not is_completed(save, entry.id):
			return i
	return maxi(0, catalog.get_level_count() - 1)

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

static func bat_count(save: SaveManager) -> int:
	return Array(save.get_value(BATS_KEY, [])).size() if save else 0

## Drops of blood (optional, DROPS_PER_LEVEL in each level): level id -> the most found in one run. Saves from before them: 0.
const DROPS_KEY := "blood_drops"
const DROPS_PER_LEVEL := 3

static func best_drops(save: SaveManager, id: String) -> int:
	return int(save.get_value(DROPS_KEY, {}).get(id, 0)) if save else 0

## Level `id` completed with `found` drops: only a better number replaces the old one.
static func record_drops(save: SaveManager, id: String, found: int) -> void:
	if save == null or found <= best_drops(save, id):
		return
	var best: Dictionary = save.get_value(DROPS_KEY, {}).duplicate()
	best[id] = found
	save.set_value(DROPS_KEY, best)

## Score for a clear (shown as moons): 3 at par, 2 within par + 1, else 1. No par (0) = 3.
## Moons for a clear: 3 at the solver's minimum, 2 at or under par (and always one turn
## over the minimum), else 1. par 0 = no par: 3. min_turns 0 = not measured: par is the minimum.
static func stars_for(sun_turns: int, par: int, min_turns: int = 0) -> int:
	if par <= 0:
		return 3
	var best := min_turns if min_turns > 0 else par
	if sun_turns <= best:
		return 3
	return 2 if sun_turns <= maxi(par, best + 1) else 1

## Level `id` finished: record stars (best kept), unlock the next level, add XP.
static func complete(save: SaveManager, catalog: LevelCatalog, id: String, stars: int = 3, xp_reward: int = 150) -> void:
	if save == null or save.progression_data == null:
		return
	migrate(save, catalog)
	save.progression.mutate(func(d: GameModels.ProgressionData) -> void:
		d.level_stars[id] = maxi(int(d.level_stars.get(id, 0)), stars)
		d.xp += xp_reward
	)
	var idx := -1
	for i in catalog.get_level_count():
		if catalog.get_entry(i) and catalog.get_entry(i).id == id:
			idx = i
	var next := catalog.get_entry(idx + 1) if idx >= 0 else null
	if next:
		var unlocked: Array = Array(save.get_value(UNLOCKED_KEY, []))
		if not unlocked.has(next.id):
			unlocked.append(next.id)
			save.set_value(UNLOCKED_KEY, unlocked)
	_refresh_counters(save, catalog)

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
