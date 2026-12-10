class_name MoveStick
extends Control
## Floating move joystick. Hidden until a move drag starts; then the ring sits where the finger
## went down and the knob follows the finger, held inside the ring. stick() is the push:
## length 0..1 after a radial deadzone, screen axes (x right, y down).

@export var radius: float = 160.0      ## knob travel from the centre, px (1080-wide base)
@export_range(0.0, 0.9) var deadzone: float = 0.12

@onready var _ring: TextureRect = $Ring
@onready var _knob: TextureRect = $Knob
var _center := Vector2.ZERO
var _push := Vector2.ZERO
var _tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func show_at(center: Vector2) -> void:
	_center = center
	_push = Vector2.ZERO
	_ring.position = center - _ring.size * 0.5
	_knob.position = center - _knob.size * 0.5
	if _tween:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.08)

## Move the knob toward the finger; returns the push (see stick()).
func follow(finger: Vector2) -> Vector2:
	var off := (finger - _center).limit_length(radius)
	_knob.position = _center + off - _knob.size * 0.5
	_push = radial_deadzone(off / radius, deadzone)
	return _push

func stick() -> Vector2:
	return _push if visible else Vector2.ZERO

func hide_stick() -> void:
	_push = Vector2.ZERO
	if not visible:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_tween.tween_callback(func() -> void: visible = false)

## Radial deadzone, rescaled so the push ramps from 0 at the deadzone edge; length capped at 1.
static func radial_deadzone(v: Vector2, dead: float) -> Vector2:
	var mag := v.length()
	if mag <= dead or mag == 0.0:
		return Vector2.ZERO
	return v / mag * minf((mag - dead) / (1.0 - dead), 1.0)
