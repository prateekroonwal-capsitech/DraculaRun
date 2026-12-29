class_name Wardrobe
extends RefCounted

## His capes, in the order they hang on the map's wardrobe sheet, and what each costs in drops of blood.
## The 16 levels hold 48 drops, all capes together cost 42: even the last one can be bought with a few drops missing.
## Static helpers like LevelProgress. A save without the keys means: he wears the violet cape and has no other yet.

const WORN_KEY := "cape"          # id of the cape he wears
const OWNED_KEY := "capes_owned"  # ids of the capes that are his, besides the violet one
const SPENT_KEY := "drops_spent"  # what they cost him

const CAPES: Array[Dictionary] = [
	{"id": "violet", "name": "night violet", "drops": 0, "line": "He has slept in it since 1431.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/violet.png"),
		"cloak": preload("res://game/assets/materials/dracula/dracula_cloak.tres"),
		"lining": preload("res://game/assets/materials/dracula/dracula_lining.tres")},
	{"id": "wine", "name": "wine red", "drops": 5, "line": "It is not wine.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/wine.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_wine.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_wine_lining.tres")},
	{"id": "black", "name": "opera black", "drops": 10, "line": "For the opera. He never watches the stage.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/black.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_black.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_black_lining.tres")},
	{"id": "gold", "name": "old gold", "drops": 12, "line": "The gold will not burn. He will.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/gold.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_gold.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_gold_lining.tres")},
	{"id": "silver", "name": "moon silver", "drops": 15, "line": "Moonlight. The only light he likes.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/silver.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_silver.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_silver_lining.tres")},
]

static func worn(save: SaveManager) -> Dictionary:
	var id := str(save.get_value(WORN_KEY, "")) if save else ""
	for cape in CAPES:
		if cape.id == id:
			return cape
	return CAPES[0]

## Puts `cape` on, for good.
static func wear(save: SaveManager, cape: Dictionary) -> void:
	save.set_value(WORN_KEY, cape.id)
	save.save_game()

static func is_owned(save: SaveManager, cape: Dictionary) -> bool:
	return cape.drops == 0 or (save != null and cape.id in save.get_value(OWNED_KEY, []))

## The drops he can spend: the best run of every level, less what he has paid. That never counts for more than his capes cost now:
## they were dearer for a day (2026-12-29), and the last one would be out of reach.
static func purse(save: SaveManager) -> int:
	if save == null:
		return 0
	var worth := 0
	for cape in CAPES:
		if is_owned(save, cape):
			worth += int(cape.drops)
	return LevelProgress.total_drops(save) - mini(int(save.get_value(SPENT_KEY, 0)), worth)

## Drops still missing for `cape`; 0 = he can buy it now.
static func missing(save: SaveManager, cape: Dictionary) -> int:
	return maxi(cape.drops - purse(save), 0)

## Buys `cape` and puts it on. False: it is his already, or he has too few drops.
static func buy(save: SaveManager, cape: Dictionary) -> bool:
	if save == null or is_owned(save, cape) or missing(save, cape) > 0:
		return false
	save.set_value(SPENT_KEY, int(save.get_value(SPENT_KEY, 0)) + int(cape.drops))
	save.set_value(OWNED_KEY, Array(save.get_value(OWNED_KEY, [])) + [cape.id])
	wear(save, cape)
	return true

## The next cape to buy (the cheapest), {} = all are his.
static func next(save: SaveManager) -> Dictionary:
	for cape in CAPES:
		if not is_owned(save, cape):
			return cape
	return {}

## The mark on the wardrobe's button.
static func can_buy(save: SaveManager) -> bool:
	var cape := next(save)
	return save != null and not cape.is_empty() and missing(save, cape) == 0

## The win sheet's line: {text, picture}. {} = all capes are his.
static func news(save: SaveManager) -> Dictionary:
	var cape := next(save)
	if cape.is_empty():
		return {}
	var n := missing(save, cape)
	var name := TranslationServer.translate(cape.name)   # static: tr() needs an object
	var text := TranslationServer.translate("Enough for the %s cape!") % name if n == 0 \
			else TranslationServer.translate("1 more drop: %s cape") % name if n == 1 else TranslationServer.translate("%d more drops: %s cape") % [n, name]
	return {"text": text, "picture": cape.picture}

## A save from before the drops bought them (2026-12-29): 10, 20 and 35 moons and seven candles of Tonight's Hunt had won capes. They stay his, for free.
static func keep_old(save: SaveManager) -> void:
	var moons := LevelProgress.total_moons(save)
	var his := []
	for c: Array in [["wine", moons >= 10], ["black", moons >= 20], ["gold", moons >= 35], ["silver", Array(save.get_value("hunt_candles", [])).size() >= 7]]:
		if c[1]:
			his.append(c[0])
	save.set_value(OWNED_KEY, his)
	for key: String in ["hunt_tonight", "hunt_candles", "capes_shown"]:
		save.delete_value(key)
