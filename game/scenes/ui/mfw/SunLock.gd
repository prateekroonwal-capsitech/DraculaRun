class_name SunLock
extends Control

## SunLock — "the sun is not yours to move" overlay on a sun control (SunJoystick /
## SunControl strip): the Order of the Dawn's seal (static SVG) over a dimmed control, plus a
## countdown label ("Sun moves in 3", "The sun is moving…"). Shown by
## ShadowRunHUD.set_sun_locked() on levels whose sun runs on a schedule (ShadowLevel
## auto_sun): near the Order's bell towers the sun machine takes the sun back.

@export var seal: Texture2D = preload("res://game/assets/sprites/single/ui/story/order_seal.svg")
## Seal size as a fraction of the backdrop (circle diameter, or the strip's height).
@export_range(0.2, 1.0) var seal_fraction: float = 0.62
@export var dim_color: Color = Color(0.04, 0.02, 0.06, 0.45)
## Dial (on): the dim backdrop is a circle of `fit_radius` px (the dial's ring; 0 = auto,
## 44% of the control's shorter side). Off: a band across the whole control (strip).
@export var round_backdrop: bool = true
@export var fit_radius: float = 0.0
@export var moving_text: String = "The sun is moving…"
@export var countdown_text: String = "Sun moves in %d"
@export var held_text: String = "Sun held: %d"
## Shown under the countdown while Hold the Sun charges are left.
@export var hold_hint_text: String = "Tap to hold it"

## Hold the Sun charges left (0 hides the hint).
var holds_left: int = 0

@export var countdown_label: Label

func _ready() -> void:
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)

## Hold the Sun is running: seconds of hold left.
func set_held(seconds_left: float) -> void:
	if countdown_label:
		countdown_label.text = held_text % int(ceil(seconds_left))
		countdown_label.modulate = Color(1.0, 0.86, 0.45)

## seconds_left: time until the sun's next move; moving: it is moving now.
func set_countdown(seconds_left: float, moving: bool) -> void:
	if countdown_label == null:
		return
	countdown_label.text = moving_text if moving else countdown_text % int(ceil(seconds_left))
	if holds_left > 0:
		countdown_label.text += "
" + hold_hint_text
	countdown_label.modulate = Color(1.0, 0.55, 0.3) if moving or seconds_left <= 2.0 else Color.WHITE

func _draw() -> void:
	var c := size * 0.5
	var extent: float
	if round_backdrop:
		var r := fit_radius if fit_radius > 0.0 else minf(size.x, size.y) * 0.44
		draw_circle(c, r, dim_color)
		extent = r * 2.0
	else:
		draw_rect(Rect2(Vector2.ZERO, size), dim_color)
		extent = minf(size.x, size.y)
	if seal:
		var side := extent * seal_fraction
		draw_texture_rect(seal, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false)
