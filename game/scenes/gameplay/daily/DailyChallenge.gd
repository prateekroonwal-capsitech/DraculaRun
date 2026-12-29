class_name DailyChallenge
extends RefCounted

## What the save knows about the Daily Challenge: the dates he has solved. Each date pays its drops once (over midnight and with
## the clock set back, too); a missed day costs nothing. The attics stand in DailyAttics, DailyPanel shows them.
## Static helpers like LevelProgress.

const SOLVED_KEY := "daily_solved"   # dates, "2026-12-29"
const FROM_LEVELS := 3               # so many levels finished before its notice hangs on the map
## On hold (user, 2026-12-29): built and tested, but nothing of it shows. true brings its notice on the map and the silver cape.
static var on: bool = false

static func today() -> String:
	return Time.get_date_string_from_system()

static func is_open(save: SaveManager, catalog: LevelCatalog) -> bool:
	return on and save != null and LevelProgress.completed_count(save, catalog) >= FROM_LEVELS

static func is_solved(save: SaveManager, date: String) -> bool:
	return save != null and Array(save.get_value(SOLVED_KEY, [])).has(date)

## The attic of `date` is solved. False: that date has paid already.
static func win(save: SaveManager, date: String) -> bool:
	if save == null or is_solved(save, date):
		return false
	save.set_value(SOLVED_KEY, Array(save.get_value(SOLVED_KEY, [])) + [date])
	save.save_game()
	return true

## All drops the solved days have paid; they buy his capes (Wardrobe.purse()).
static func drops(save: SaveManager) -> int:
	return Array(save.get_value(SOLVED_KEY, [])).size() * DailyBoard.DROPS if save else 0
