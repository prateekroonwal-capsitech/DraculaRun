class_name GoalMoons
extends HBoxContainer
## A level's three goals, a moon each with the goal's sign on it, lit once the goal is reached: on the map before Play, in the pause
## and on the win panel (the same three moons everywhere).

## A moon lit up in light_up(), nth = 0 for the first one.
signal moon_shown(nth: int)

const MOON_LIT: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_lit.png")
const MOON_DIM: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_dim.png")
const SIGNS := {
	LevelCatalogEntry.Goal.FEW_TURNS: preload("res://game/assets/sprites/single/ui/score/goal_turns.png"),
	LevelCatalogEntry.Goal.LOST_BAT: preload("res://game/assets/sprites/single/ui/score/goal_bat.png"),
	LevelCatalogEntry.Goal.NOT_SEEN: preload("res://game/assets/sprites/single/ui/score/goal_seen.png"),
	LevelCatalogEntry.Goal.RING_UNDER_HALF: preload("res://game/assets/sprites/single/ui/score/goal_ring.png"),
	LevelCatalogEntry.Goal.ALL_DROPS: preload("res://game/assets/sprites/single/ui/score/goal_drops.png"),
}
const TEXTS := {
	LevelCatalogEntry.Goal.LOST_BAT: "Find the\nlost bat",
	LevelCatalogEntry.Goal.NOT_SEEN: "Nobody\nsees you",
	LevelCatalogEntry.Goal.RING_UNDER_HALF: "Burn less\nthan half",
	LevelCatalogEntry.Goal.ALL_DROPS: "Find all\n3 drops",
}

@export var moon_size: float = 128.0
## The words under the moons (off on the map: no room there).
@export var words: bool = true

## `reached`: bits, bit i = goals[i] (LevelProgress.reached_goals()). par is for the words of "few sun turns".
func show_goals(goals: Array, reached: int, par: int = 0) -> void:
	for i in goals.size():
		var moon := _moon(i)
		moon.custom_minimum_size = Vector2.ONE * moon_size
		(moon.get_child(0) as TextureRect).texture = SIGNS[goals[i]]
		var text := get_child(i).get_child(1) as Label
		text.visible = words
		text.text = TEXTS.get(goals[i], tr("Turn the sun\nonce at most") if par == 1 else tr("Turn the sun\n%d times at most") % par)
		_set_lit(i, reached >> i & 1 == 1)

## The win panel: the reached moons light up one after another. wait = seconds before the first one, and between two.
func light_up(reached: int, wait: Vector2) -> void:
	var tw := create_tween()
	tw.tween_interval(wait.x)
	var nth := 0
	for i in get_child_count():
		if reached >> i & 1:
			tw.tween_callback(_pop.bind(i, nth))
			tw.tween_interval(wait.y)
			nth += 1

func _pop(i: int, nth: int) -> void:
	_set_lit(i, true)
	moon_shown.emit(nth)
	if UiMotion.reduced:
		return
	var moon := _moon(i)
	moon.offset_transform_enabled = true   # not `scale`: the row resets that
	moon.offset_transform_scale = Vector2.ONE * 1.7
	moon.create_tween().tween_property(moon, "offset_transform_scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _moon(i: int) -> TextureRect:
	return get_child(i).get_child(0) as TextureRect

func _set_lit(i: int, lit: bool) -> void:
	_moon(i).texture = MOON_LIT if lit else MOON_DIM
	(_moon(i).get_child(0) as TextureRect).self_modulate = Color(0.16, 0.07, 0.2) if lit else Color(0.85, 0.8, 0.95, 0.6)
	(get_child(i).get_child(1) as Label).self_modulate = Color(1.0, 0.86, 0.5) if lit else Color(0.75, 0.7, 0.8)
