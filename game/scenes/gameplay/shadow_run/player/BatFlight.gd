class_name BatFlight
extends Node3D

## BatFlight — the flock he turns into to cross the sun (DraculaController.fly_to()), and the ring on the ground where he would land.
## The bat a bite brings him (one at most) waits in the Fly button (ShadowRunHUD.fly_bat()).

## Where they hang in the scene is their place in the flock.
@export var bats: Array[Sprite3D]
## The ring where the Fly button would take him.
@export var landing: MeshInstance3D
@export var flaps_per_second: float = 2.4
## How high the flock rises on the way (m).
@export var rise: float = 1.1

var is_ready: bool = false          # one flight is his
var spot: Vector3 = Vector3.INF     # where he would land now, INF = nowhere
var _places: Array[Vector3] = []
var _flying: float = 0.0            # 0..1 on the way over
var _t: float = 0.0

func _ready() -> void:
	for b in bats:
		_places.append(b.position)
		b.hide()
	landing.hide()
	set_process(false)

## Ring and flock on screen for a moment behind the loading curtain: a phone compiles them there and not at the first flight.
func warm_up(on: bool) -> void:
	landing.global_position = global_position + Vector3.UP * 0.05   # what is off screen isn't compiled
	landing.visible = on
	for b in bats:
		b.visible = on

## Puts the ring on the ground at `at`; INF takes it away.
func show_landing(at: Vector3) -> void:
	spot = at
	landing.visible = at.is_finite()
	if landing.visible:
		landing.global_position = at + Vector3.UP * 0.05
	set_process(landing.visible)

## `t` 0..1 on the way; 1 = he is himself again and the bats are gone.
func set_flying(t: float) -> void:
	_flying = t
	for b in bats:
		b.visible = t < 1.0
	set_process(t < 1.0)

func _process(delta: float) -> void:
	_t += delta
	landing.scale = Vector3.ONE * (1.0 + 0.12 * sin(_t * 5.0))
	if landing.visible:
		return
	var spread := sin(PI * clampf(_flying, 0.04, 0.96)) ** 0.5   # out of him and back into him
	for i in bats.size():
		bats[i].frame = int(_t * flaps_per_second * 8.0 + i * 3.0) % 8
		var sway := Vector3(sin(_t * 9.0 + i * 2.1), sin(_t * 7.0 + i * 1.3), sin(_t * 8.0 + i)) * 0.14
		bats[i].global_position = global_position + (_places[i] + sway) * spread + Vector3.UP * (1.0 + rise * sin(PI * _flying))
