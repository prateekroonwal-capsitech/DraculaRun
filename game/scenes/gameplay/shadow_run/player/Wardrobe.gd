class_name Wardrobe
extends RefCounted

## His capes, in the order they hang on the map's wardrobe sheet: what each costs (moons, the last one
## the candles of Tonight's Hunt) and what the save says about them.
## Static helpers like LevelProgress. A save without the keys means: he wears the violet cape and has won no other yet.

const WORN_KEY := "cape"          # id of the cape he wears
const SHOWN_KEY := "capes_shown"  # how many of his capes the wardrobe has shown him: one more puts a mark on its button

const CAPES: Array[Dictionary] = [
	{"id": "violet", "name": "night violet", "moons": 0, "line": "He has slept in it since 1431.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/violet.png"),
		"cloak": preload("res://game/assets/materials/dracula/dracula_cloak.tres"),
		"lining": preload("res://game/assets/materials/dracula/dracula_lining.tres")},
	{"id": "wine", "name": "wine red", "moons": 10, "line": "It is not wine.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/wine.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_wine.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_wine_lining.tres")},
	{"id": "black", "name": "opera black", "moons": 20, "line": "For the opera. He never watches the stage.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/black.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_black.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_black_lining.tres")},
	{"id": "gold", "name": "old gold", "moons": 35, "line": "The gold will not burn. He will.",
		"picture": preload("res://game/assets/sprites/single/ui/capes/gold.png"),
		"cloak": preload("res://game/assets/materials/dracula/cape_gold.tres"),
		"lining": preload("res://game/assets/materials/dracula/cape_gold_lining.tres")},
	{"id": "silver", "name": "moon silver", "candles": TonightsHunt.CANDLES, "line": "Moonlight. The only light he likes.",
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

static func is_won(save: SaveManager, cape: Dictionary) -> bool:
	return _missing(save, cape) <= 0

static func won(save: SaveManager) -> Array[Dictionary]:
	return CAPES.filter(func(cape: Dictionary) -> bool: return is_won(save, cape))

## What `cape` still costs: "6 more moons", "1 more candle".
static func price(save: SaveManager, cape: Dictionary) -> String:
	var n := _missing(save, cape)
	return "%d more %s%s" % [n, "candle" if cape.has("candles") else "moon", "" if n == 1 else "s"]

static func _missing(save: SaveManager, cape: Dictionary) -> int:
	return cape.candles - TonightsHunt.candles(save) if cape.has("candles") else cape.moons - LevelProgress.total_moons(save)

## The win panel's line: {text, picture}. The cape this run has won (`before` = won() before it), else the next one the moons will
## bring, without a picture; {} = they have brought them all.
static func news(save: SaveManager, before: Array[Dictionary]) -> Dictionary:
	var fresh := won(save).filter(func(cape: Dictionary) -> bool: return not before.has(cape))
	if fresh:
		return {"text": "New cape: %s" % fresh[-1].name, "picture": fresh[-1].picture}
	for cape in CAPES:
		if cape.has("moons") and not is_won(save, cape):
			return {"text": "%s: %s cape" % [price(save, cape), cape.name], "picture": null}
	return {}

## The line under the hunt's candles.
static func hunt_prize(save: SaveManager) -> String:
	var cape := CAPES[-1]
	return "All seven burn. The %s cape is his." % cape.name if is_won(save, cape) else "%s: %s cape" % [price(save, cape), cape.name]

## A cape has become his since he last looked.
static func has_new(save: SaveManager) -> bool:
	return save != null and won(save).size() > int(save.get_value(SHOWN_KEY, 1))

static func mark_shown(save: SaveManager) -> void:
	if has_new(save):
		save.set_value(SHOWN_KEY, won(save).size())
		save.save_game()
