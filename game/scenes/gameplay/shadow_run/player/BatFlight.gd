class_name BatFlight
extends Node3D

## BatFlight — the bat a bite brings him (one at most): it circles his hat and flies ahead to where he would land.
## Used, it is one of the flock he turns into (DraculaController.fly_to()).

## [0] is the one that stays with him. Where they hang in the scene is their place in the flock.
@export var bats: Array[Sprite3D]
## How far from him and how high the waiting bat circles (m), and how fast.
@export var circle: Vector2 = Vector2(0.75, 2.05)
@export var circles_per_second: float = 0.4
@export var flaps_per_second: float = 2.4
## How high the flock rises on the way (m).
@export var rise: float = 1.1

var is_ready: bool = false          # one flight is his
var _places: Array[Vector3] = []
var _flying: float = -1.0           # 0..1 on the way over, -1 = not flying
var _ahead: Vector3 = Vector3.INF   # where he would land
var _ahead_left: float = 0.0
var _t: float = 0.0

@onready var _him := (get_parent() as DraculaController).body_visual

func _ready() -> void:
	for b in bats:
		_places.append(b.position)
		b.hide()
	set_process(false)

## A bat comes over from `from`, the bitten guard.
func join(from: Vector3) -> void:
	if is_ready:
		return
	is_ready = true
	bats[0].global_position = from
	set_process(true)

## The stick points at a place he could fly to: the bat shows it as long as this is called.
func point_to(land: Vector3) -> void:
	_ahead = land + Vector3.UP * 0.9
	_ahead_left = 0.25

## `t` 0..1 on the way; 1 = he is himself again and the bats are gone.
func set_flying(t: float) -> void:
	is_ready = false
	_flying = t if t < 1.0 else -1.0
	for b in bats:
		b.visible = t < 1.0
	set_process(t < 1.0)

func _process(delta: float) -> void:
	_t += delta
	for i in bats.size():
		bats[i].frame = int(_t * flaps_per_second * 8.0 + i * 3.0) % 8
	if _flying >= 0.0:
		var spread := sin(PI * clampf(_flying, 0.04, 0.96)) ** 0.5   # out of him and back into him
		for i in bats.size():
			var sway := Vector3(sin(_t * 9.0 + i * 2.1), sin(_t * 7.0 + i * 1.3), sin(_t * 8.0 + i)) * 0.14
			bats[i].global_position = global_position + (_places[i] + sway) * spread + Vector3.UP * (1.0 + rise * sin(PI * _flying))
		return
	_ahead_left -= delta
	var a := _t * circles_per_second * TAU
	var at := _ahead if _ahead_left > 0.0 else global_position + Vector3(cos(a) * circle.x, circle.y + 0.1 * sin(_t * 3.0), sin(a) * circle.x)
	bats[0].global_position = bats[0].global_position.lerp(at, 1.0 - exp(-6.0 * delta))
	bats[0].visible = is_ready and _him.mesh.visible   # it hides with him
