class_name Crow
extends Area3D

## A crow in the street: hops about, and flies up when Dracula comes near. Placed along the way by tools/make_level.py.
## Only for the eye and the ear (RunFeedback plays its caw): guards do not notice.

signal flew

const FLY: Array[Texture2D] = [preload("res://game/assets/sprites/single/ui/globe/crow_0.png"), preload("res://game/assets/sprites/single/ui/globe/crow_1.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_2.png"), preload("res://game/assets/sprites/single/ui/globe/crow_3.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_4.png"), preload("res://game/assets/sprites/single/ui/globe/crow_5.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_6.png"), preload("res://game/assets/sprites/single/ui/globe/crow_7.png")]

@export var sprite: Sprite3D
@export var fly_time: float = 2.2

var _hop: Tween
var _away := Vector3.ZERO
var _time := 0.0

func _ready() -> void:
	set_process(false)
	body_entered.connect(_fly_up)
	_hop_about()

func _hop_about() -> void:
	if UiMotion.reduced:
		return
	_hop = create_tween()
	_hop.tween_interval(randf_range(1.2, 3.5))
	_hop.tween_callback(func() -> void: sprite.flip_h = randf() < 0.5)
	_hop.tween_property(sprite, "position:y", sprite.position.y + 0.12, 0.09).set_ease(Tween.EASE_OUT)
	_hop.tween_property(sprite, "position:y", sprite.position.y, 0.09).set_ease(Tween.EASE_IN)
	_hop.tween_callback(_hop_about)

func _fly_up(from: Node3D) -> void:
	if is_processing():
		return
	if _hop:
		_hop.kill()
	var side := global_position.x - from.global_position.x
	_away = Vector3(2.6 if side >= 0.0 else -2.6, 2.4, -1.2)
	sprite.flip_h = _away.x < 0.0
	set_process(true)
	flew.emit()

func _process(delta: float) -> void:
	_time += delta
	if _time > fly_time:
		queue_free()
		return
	sprite.position += _away * (0.6 + _time) * delta
	sprite.texture = FLY[int(_time / 0.045) % FLY.size()]
