class_name TonightsHunt
extends RefCounted

## Tonight's Hunt: one finished level and one rule a day, by the phone's own date. A missed night costs nothing.
## Static helpers like LevelProgress. The map picks the hunt and writes it down, a level plays the one written down: a run that
## goes on past midnight still counts. A save without the keys means: none picked, no candle burns.

enum Rule { FEWER_TURNS, NOT_SEEN, NO_HIDING, RING_UNDER_QUARTER }

const TONIGHT_KEY := "hunt_tonight"   # {date, level (its id), rule, won}
const CANDLES_KEY := "hunt_candles"   # the dates that lit a candle: none can light a second one, even with the clock set back
const CANDLES := 7                    # as many win the silver cape (Wardrobe)
const FROM_LEVELS := 3                # finished levels; before that there is no hunt

## The hunt of `date`; {} = too few levels finished. Picked once a day, so finishing another level doesn't change it.
static func tonight(save: SaveManager, catalog: LevelCatalog, date: String = Time.get_date_string_from_system()) -> Dictionary:
	var finished := catalog.entries.filter(func(e: LevelCatalogEntry) -> bool: return LevelProgress.is_completed(save, e.id))
	if finished.size() < FROM_LEVELS:
		return {}
	var hunt: Dictionary = save.get_value(TONIGHT_KEY, {})
	if hunt.get("date", "") == date and finished.any(func(e: LevelCatalogEntry) -> bool: return e.id == hunt.level):
		return hunt
	var day := int(Time.get_unix_time_from_datetime_string(date) / 86400.0)
	var entry: LevelCatalogEntry = finished[day % finished.size()]   # never the same level two nights running
	var rules := rules_for(entry)
	hunt = {"date": date, "level": entry.id, "rule": rules[rand_from_seed(day)[0] % rules.size()], "won": _dates(save).has(date)}
	save.set_value(TONIGHT_KEY, hunt)
	save.save_game()
	return hunt

## Only rules this level can be won under. The goals tell what it has: a sun that he turns, guards or none.
static func rules_for(entry: LevelCatalogEntry) -> Array[Rule]:
	var out: Array[Rule] = []
	if entry.goals.has(LevelCatalogEntry.Goal.FEW_TURNS):
		out.append(Rule.FEWER_TURNS)
	if entry.goals.has(LevelCatalogEntry.Goal.NOT_SEEN):
		out.append(Rule.NOT_SEEN)
		if not entry.needs_hiding:
			out.append(Rule.NO_HIDING)
	else:
		out.append(Rule.RING_UNDER_QUARTER)
	return out

## The hunt that is on in level `id`; {} = tonight's is another level, or it is won.
static func in_level(save: SaveManager, id: String) -> Dictionary:
	var hunt: Dictionary = save.get_value(TONIGHT_KEY, {}) if save else {}
	return hunt if id != "" and hunt.get("level", "") == id and not hunt.won else {}

## run = as for LevelProgress.goals_of_run(), and hid (he has been in a hiding spot).
static func is_kept(hunt: Dictionary, run: Dictionary) -> bool:
	match int(hunt.rule):   # a float once it has been in the save file
		Rule.FEWER_TURNS: return run.turns < run.par
		Rule.NOT_SEEN: return not run.seen
		Rule.NO_HIDING: return not run.hid
		Rule.RING_UNDER_QUARTER: return run.ring < 25.0
	return false

## `hunt` is won: true if that lights another candle.
static func win(save: SaveManager, hunt: Dictionary) -> bool:
	hunt.won = true
	save.set_value(TONIGHT_KEY, hunt)
	var dates := _dates(save)
	if dates.size() >= CANDLES or dates.has(hunt.date):
		return false
	save.set_value(CANDLES_KEY, dates + [hunt.date])
	return true

static func candles(save: SaveManager) -> int:
	return _dates(save).size()

static func _dates(save: SaveManager) -> Array:
	return save.get_value(CANDLES_KEY, []) if save else []
