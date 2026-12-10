class_name MoveMarker
extends Node3D

## MoveMarker — the ring that answers a tap on a hiding spot: it pulses in the "go" colour
## where Dracula will go (red/grey when he can't), then fades.
## Ring mesh and both materials are authored in MoveMarker.tscn.

@export var ring: MeshInstance3D
@export var ok_material: Material
@export var fail_material: Material
@export var pulse_time: float = 0.45
@export var start_scale: float = 0.35

var _tween: Tween

func _ready() -> void:
	visible = false

func play_at(world: Vector3, ok: bool) -> void:
	global_position = world + Vector3(0.0, 0.03, 0.0)
	ring.material_override = ok_material if ok else fail_material
	visible = true
	ring.scale = Vector3.ONE * start_scale
	ring.transparency = 0.0
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(ring, "scale", Vector3.ONE, pulse_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(ring, "transparency", 1.0, pulse_time).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: visible = false)

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
