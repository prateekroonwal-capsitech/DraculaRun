class_name HuntCandles
extends HBoxContainer
## The seven candles of Tonight's Hunt, on its sheet and on the win panel.

const LIT := preload("res://game/assets/sprites/single/ui/hunt/candle_lit.png")
const OUT := preload("res://game/assets/sprites/single/ui/hunt/candle_out.png")

@export var candle_size := Vector2(96, 160)

func _ready() -> void:
	for candle: TextureRect in get_children():
		candle.custom_minimum_size = candle_size

func show_lit(n: int) -> void:
	for i in get_child_count():
		(get_child(i) as TextureRect).texture = LIT if i < n else OUT

## The nth candle takes fire.
func light(n: int) -> void:
	show_lit(n)
	if UiMotion.reduced:
		return
	var candle := get_child(n - 1) as TextureRect
	candle.offset_transform_enabled = true   # not `scale`: the row resets that
	candle.offset_transform_scale = Vector2.ONE * 1.6
	candle.create_tween().tween_property(candle, "offset_transform_scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
