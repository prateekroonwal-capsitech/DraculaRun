class_name HuntRule
extends HBoxContainer
## Tonight's rule: its sign, its words and a small line under them, on the hunt's sheet and in the pause.

const SIGNS := {
	TonightsHunt.Rule.FEWER_TURNS: preload("res://game/assets/sprites/single/ui/hunt/rule_turns.png"),
	TonightsHunt.Rule.NOT_SEEN: preload("res://game/assets/sprites/single/ui/hunt/rule_seen.png"),
	TonightsHunt.Rule.NO_HIDING: preload("res://game/assets/sprites/single/ui/hunt/rule_hide.png"),
	TonightsHunt.Rule.RING_UNDER_QUARTER: preload("res://game/assets/sprites/single/ui/hunt/rule_ring.png"),
}
const TEXTS := {
	TonightsHunt.Rule.FEWER_TURNS: "One sun turn less",
	TonightsHunt.Rule.NOT_SEEN: "Nobody sees you",
	TonightsHunt.Rule.NO_HIDING: "No hiding",
	TonightsHunt.Rule.RING_UNDER_QUARTER: "Burn less than a quarter",
}
const LINES := {
	TonightsHunt.Rule.FEWER_TURNS: "Less than its moon allows.",
	TonightsHunt.Rule.NOT_SEEN: "Not one guard. Not once.",
	TonightsHunt.Rule.NO_HIDING: "The barrels stay empty.",
	TonightsHunt.Rule.RING_UNDER_QUARTER: "Rare, not medium.",
}

@onready var _sign: TextureRect = $Sign
@onready var _rule: Label = $Words/Rule
@onready var _line: Label = $Words/Line

## `line` = the small one, its joke if left out. Broken: this run can't keep the rule any more.
func show_rule(rule: int, line: String = LINES[rule], broken: bool = false) -> void:
	_sign.texture = SIGNS[rule]
	_rule.text = TEXTS[rule]
	_line.text = line
	modulate = Color(0.62, 0.58, 0.68) if broken else Color.WHITE
