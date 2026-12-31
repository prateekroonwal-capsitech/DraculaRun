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
## He came with all keys and turned one: the lock springs open.
signal unlocked

## Glow shown while a shaded route to the goal exists.
@export var connected_glow: Node3D
## Seconds for the glow to fade in/out.
@export var glow_fade_time: float = 0.25

## The lock drawn on the door while it is locked.
@export var lock_mark: Sprite3D
## The key in it, its tip on the keyhole; shown when he turns it.
@export var key_mark: Sprite3D
@export var open_lock: Texture2D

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
			_locked = true   # it hangs there until he turns the key
		if lock_mark:
			lock_mark.visible = _locked

## The lock hangs from here, m above its middle.
const SHACKLE := 0.36

## For somebody at its right: the hand towards the street holds its edge, the one at the door its ring. m from its middle.
const GRIPS: Array[Vector3] = [Vector3(0.4, 0.05, 0.12), Vector3(0.28, 0.24, 0.05)]
const KEY_BOW := Vector3(0.35, 0.45, 0.06)   # m from the key's tip
## Seconds from the key at the lock until the lock falls.
const KEY_TIME := 0.6

var _lock_at: Vector3
var _swing := 0.0   # radians, where the lock hangs now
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
	_new_door_tween()
	if open:
		_door_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_door_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_door_tween.tween_method(_turn_leaves, 0.0 if open else swing_degrees, swing_degrees if open else 0.0, open_time if open else shut_time)

func is_locked() -> bool:
	return _locked

## He turns the key from one side (-1 left, 1 right) and pulls it out: the lock springs open, falls to the other side and stays there.
func unlock(side: float) -> void:
	_locked = false
	key_mark.flip_h = side < 0.0
	key_mark.offset.x *= side
	key_mark.rotation.z = 0.4 * side
	key_mark.show()
	var hole := key_mark.position
	var tw := create_tween()
	tw.tween_property(key_mark, "position", hole, 0.16).from(hole + Vector3(0.06 * side, 0.22, 0.05))
	tw.tween_property(key_mark, "rotation:z", -0.47 * side, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		lock_mark.texture = open_lock
		unlocked.emit())
	tw.tween_property(lock_mark, "position:y", _lock_at.y + 0.1, KEY_TIME - 0.46).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(key_mark, "scale", Vector3.ONE * 0.01, KEY_TIME - 0.46)
	tw.tween_callback(key_mark.hide)
	# It lies tipped over: from its middle to its lowest corner it is 0.41 m, on the way there up to 0.49, so it has tipped before it touches the ground (0.22 s).
	tw.tween_property(lock_mark, "position:y", 0.42, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lock_mark, "position:x", -0.8 * side, 0.45)
	tw.parallel().tween_property(lock_mark, "position:z", _lock_at.z + 0.5, 0.45)
	tw.parallel().tween_property(lock_mark, "rotation:z", 1.3 * side, 0.2)

## Locked and he pulls from one side (-1 left, 1 right): the leaves strain, the lock comes `far` radians towards him, he hangs
## on it for `hold` s, then all of it springs back. The lock holds.
func rattle(side: float = 1.0, far: float = 0.3, hold: float = 0.0) -> void:
	rattled.emit()
	_new_door_tween()
	_door_tween.tween_method(_pull, _swing, side * far, 0.09)
	if hold > 0.0:
		_door_tween.tween_method(func(t: float) -> void: _pull(side * far * (1.0 + 0.09 * sin(t * 75.0))), 0.0, hold, hold)
	_door_tween.tween_method(_pull, side * far, 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## The lock swings about its shackle, the leaves bulge outwards with it.
func _pull(angle: float) -> void:
	_swing = angle
	_turn_leaves(-rattle_degrees * minf(absf(angle) * 3.0, 1.0))
	if lock_mark:
		lock_mark.rotation.z = angle
		lock_mark.position = _lock_at + Vector3(sin(angle), 1.0 - cos(angle), 0.0) * SHACKLE

## Where his left and his right wrist are while he holds the lock from one side (-1 left, 1 right).
func grips(side: float) -> Array[Vector3]:
	var hands: Array[Vector3] = []
	for at: Vector3 in GRIPS:
		hands.append(lock_mark.to_global(at * Vector3(side, 1.0, 1.0)))
	if side < 0.0:   # his left hand is the one at the door now
		hands.reverse()
	return hands

## The same while he turns the key: the hand towards the street has the key.
func key_grips(side: float) -> Array[Vector3]:
	var hands := grips(side)
	hands[0 if side > 0.0 else 1] = key_mark.to_global(KEY_BOW * Vector3(side, 1.0, 1.0))
	return hands

func _new_door_tween() -> void:
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

## Degrees inwards; the right leaf mirrors the left.
func _turn_leaves(degrees: float) -> void:
	for i in leaves.size():
		leaves[i].rotation_degrees.y = degrees * (1.0 if i == 0 else -1.0)
