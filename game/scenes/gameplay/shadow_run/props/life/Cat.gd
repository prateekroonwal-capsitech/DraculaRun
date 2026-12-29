class_name Cat
extends PassBy

## A cat in the street: it strolls to and fro beside the way, sits down, swings its tail, blinks and goes on. When Dracula comes
## near it runs from him, to the end of its way that is farther off. Placed by tools/make_level.py (`cats`).

## The pictures in cat.png: it sits (0), five of a gallop, six of a walk, sits with its eyes shut, sits with the tail swung.
const GALLOP := 1
const WALK := 6
const BLINK := 12
const TAIL: Array[int] = [0, 13, 14, 14, 13, 0]
## So far (m) it gets with each picture: its feet do not slide.
const GALLOP_STEP := 0.45
const WALK_STEP := 0.085

@export var sprite: Sprite3D
## Its way (m, from where it stands first).
@export var run := Vector3(6.0, 0.0, 0.0)
@export var run_speed: float = 6.0
@export var walk_speed: float = 0.9
## Seconds it sits between two walks.
@export var rest := Vector2(1.5, 4.0)

var _home: Vector3
var _at := 0.0        # m along its way
var _to := 0.0
var _flees := false
var _sat := 0.0       # s it has been sitting
var _rest := 1.0

func _ready() -> void:
	super()
	_home = position

func _answer(dracula: Node3D) -> void:
	var from_start := dracula.global_position.distance_to(global_position - position + _home)
	var from_end := dracula.global_position.distance_to(global_position - position + _home + run)
	_to = run.length() if from_end > from_start else 0.0
	_flees = true

func _process(delta: float) -> void:
	if is_equal_approx(_at, _to):
		_sit(delta)
		return
	var on := signf(_to - _at)
	_at = move_toward(_at, _to, (run_speed if _flees else walk_speed) * delta)
	position = _home + run.normalized() * _at
	sprite.flip_h = run.x * on < 0.0
	sprite.frame = GALLOP + int(_at / GALLOP_STEP * on + 1000.0) % 5 if _flees else WALK + int(_at / WALK_STEP * on + 6000.0) % 6
	if is_equal_approx(_at, _to):
		_flees = false
		_sat = 0.0
		_rest = randf_range(rest.x, rest.y)

func _sit(delta: float) -> void:
	_sat += delta
	var swing := int(fmod(_sat, 1.6) / 0.13)
	sprite.frame = TAIL[swing] if swing < TAIL.size() else (BLINK if fmod(_sat, 2.3) > 2.15 else 0)
	if _sat > _rest:
		# at least a third of its way, else it would only take a step
		var length := run.length()
		_to = fmod(_at + randf_range(length / 3.0, length * 2.0 / 3.0), length)
