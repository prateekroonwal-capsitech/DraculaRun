class_name LevelGoal
extends Area3D

## LevelGoal — the level's exit (props/goal/CryptDoor.tscn). Fires `reached` when
## Dracula's body enters the area. `set_connected(true)` lights the glow ring when
## the shadow region Dracula stands in reaches the goal.

signal reached
## Dracula touched the door while keys are left (CryptKey).
signal refused
## The leaves begin to swing open or shut / jerk against the lock.
signal swung(open: bool)
signal rattled
## He came with all keys: the lock falls off.
signal unlocked

## Glow shown while a shaded route to the goal exists.
@export var connected_glow: Node3D
## Seconds for the glow to fade in/out.
@export var glow_fade_time: float = 0.25

## The lock drawn on the door while it is locked.
@export var lock_mark: Node3D

@export_group("Door")
## The two leaves, left and right, each turning about its own origin (the hinge).
@export var leaves: Array[Node3D] = []
@export var swing_degrees: float = 100.0
@export var open_time: float = 0.6
@export var shut_time: float = 0.28
## How far the leaves jerk when he pulls at a locked door.
@export var rattle_degrees: float = 5.0

## Keys still to find; the door opens at 0.
var keys_left: int = 0:
	set(v):
		keys_left = v
		if v > 0:
			_locked = true   # it hangs there until he opens the door
		if lock_mark:
			lock_mark.visible = _locked

## The lock hangs from here, m above its middle.
const SHACKLE := 0.36

var _lock_at: Vector3
var _locked: bool = false
var _connected: bool = false
var _tween: Tween
var _door_tween: Tween

func _ready() -> void:
	if lock_mark:
		_lock_at = lock_mark.position
	body_entered.connect(func(_body: Node3D) -> void: (refused if keys_left > 0 else reached).emit())
	if connected_glow:
		connected_glow.visible = false
		connected_glow.scale = Vector3.ONE * 0.6

func set_connected(on: bool) -> void:
	if on == _connected or connected_glow == null:
		return
	_connected = on
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if on:
		connected_glow.visible = true
		_tween.tween_property(connected_glow, "scale", Vector3.ONE, glow_fade_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(connected_glow, "scale", Vector3.ONE * 0.6, glow_fade_time)
		_tween.tween_callback(func() -> void: connected_glow.visible = false)

## The middle of the shut door, on the ground.
func door_position() -> Vector3:
	return (leaves[0].global_position + leaves[1].global_position) * 0.5

## Both leaves swing inwards, or fall shut.
func swing(open: bool) -> void:
	swung.emit(open)
	if open and _locked:
		_drop_lock()
	_new_door_tween()
	if open:
		_door_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_door_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_door_tween.tween_method(_turn_leaves, 0.0 if open else swing_degrees, swing_degrees if open else 0.0, open_time if open else shut_time)

func _drop_lock() -> void:
	_locked = false
	unlocked.emit()
	if lock_mark == null:
		return
	var tw := create_tween()
	tw.tween_property(lock_mark, "position:y", 0.2, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lock_mark, "position:z", lock_mark.position.z + 0.55, 0.3)
	tw.parallel().tween_property(lock_mark, "rotation:z", 1.2, 0.4)
	tw.tween_interval(0.9)
	tw.tween_property(lock_mark, "modulate:a", 0.0, 0.4)
	tw.tween_callback(lock_mark.hide)

## Locked and he pulls from one side (-1 left, 1 right): the leaves strain, the lock comes `far` radians towards him, he hangs
## on it for `hold` s, then all of it springs back. The lock holds.
func rattle(side: float = 1.0, far: float = 0.3, hold: float = 0.0) -> void:
	rattled.emit()
	_new_door_tween()
	_door_tween.tween_method(_pull.bind(side * far), 0.0, 1.0, 0.09)
	if hold > 0.0:
		_door_tween.tween_method(func(t: float) -> void: _pull(1.0 + 0.09 * sin(t * 75.0), side * far), 0.0, hold, hold)
	_door_tween.tween_method(_pull.bind(side * far), 1.0, 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## `t` 0 = at rest, 1 = pulled: the leaves bulge outwards, the lock swings about its shackle.
func _pull(t: float, angle: float) -> void:
	_turn_leaves(-rattle_degrees * maxf(t, 0.0))
	if lock_mark:
		lock_mark.rotation.z = angle * t
		lock_mark.position = _lock_at + Vector3(sin(angle * t), 1.0 - cos(angle * t), 0.0) * SHACKLE

func _new_door_tween() -> void:
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

## Degrees inwards; the right leaf mirrors the left.
func _turn_leaves(degrees: float) -> void:
	for i in leaves.size():
		leaves[i].rotation_degrees.y = degrees * (1.0 if i == 0 else -1.0)
