class_name SunLock
extends Control

## SunLock — "the sun is not yours to move", in the stick's corner, for stick and slider players
## alike: the Order of the Dawn's seal on a dim disc, plus a
## countdown label ("Sun moves in 3", "The sun is moving…"). Shown by
## ShadowRunHUD.set_sun_locked() on levels whose sun runs on a schedule (ShadowLevel
## auto_sun): near the Order's bell towers the sun machine takes the sun back.

@export var seal: Texture2D = preload("res://game/assets/sprites/single/ui/story/order_seal.png")
## Seal size as a fraction of the disc.
@export_range(0.2, 1.0) var seal_fraction: float = 0.62
@export var dim_color: Color = Color(0.04, 0.02, 0.06, 0.45)
## The dim disc's radius, px.
@export var fit_radius: float = 128.0
@export var moving_text: String = "The sun is moving…"
@export var countdown_text: String = "Sun moves in %d"

@export var countdown_label: Label

func _ready() -> void:
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)

## seconds_left: time until the sun's next move; moving: it is moving now.
func set_countdown(seconds_left: float, moving: bool) -> void:
	if countdown_label == null:
		return
	countdown_label.text = moving_text if moving else tr(countdown_text) % int(ceil(seconds_left))
	countdown_label.modulate = Color(1.0, 0.55, 0.3) if moving or seconds_left <= 2.0 else Color.WHITE

func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, fit_radius, dim_color)
	if seal:
		var side := fit_radius * 2.0 * seal_fraction
		draw_texture_rect(seal, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false)
