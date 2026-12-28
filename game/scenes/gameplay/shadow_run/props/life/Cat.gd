class_name Cat
extends PassBy

## A cat in the street: it sits and looks, runs ahead when Dracula comes near, sits down again beside the way and watches him
## go by. Placed by tools/make_level.py (`cats`).

const FRAME_TIME := 0.075

@export var sprite: Sprite3D
## The way it runs (m, from where it sits).
@export var run := Vector3(6.0, 0.0, 0.0)
@export var speed: float = 6.0

var _time := 0.0

func _ready() -> void:
	super()
	set_process(false)

func _answer(_dracula: Node3D) -> void:
	set_deferred(&"monitoring", false)
	sprite.flip_h = run.x < 0.0
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	sprite.frame = 1 + int(_time / FRAME_TIME) % 5
	sprite.position += run.normalized() * speed * delta
	if _time * speed > run.length():
		sprite.position = run + Vector3.UP * sprite.position.y
		sprite.frame = 0
		set_process(false)
