class_name PassBy
extends Area3D

## Something in the street answers when Dracula passes: washing rocks, a sign swings, leaves fall. Only for the eye and the
## ear (RunFeedback plays its sound): guards do not notice. tools/make_landmarks.gd builds it into the landmarks.

signal noticed

@export var radius: float = 3.0
## These rock about their own x axis.
@export var swings: Array[Node3D] = []
@export var burst: GPUParticles3D
@export var sound: AudioStream
@export var swing_degrees: float = 13.0
## Seconds until it answers again.
@export var again_after: float = 5.0

var _quiet_until := 0

func _ready() -> void:
	(($Shape as CollisionShape3D).shape as SphereShape3D).radius = radius   # each has its own: local to the scene
	body_entered.connect(_on_near)

func _on_near(dracula: Node3D) -> void:
	if Time.get_ticks_msec() < _quiet_until:
		return
	_quiet_until = Time.get_ticks_msec() + int(again_after * 1000.0)
	noticed.emit()
	_answer(dracula)

func _answer(dracula: Node3D) -> void:
	if burst:
		burst.restart()
	var push := deg_to_rad(swing_degrees) * (0.3 if UiMotion.reduced else 1.0)
	for s in swings:
		if dracula.global_position.z < s.global_position.z:
			push = -push   # away from him
		var rock := s.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		for k in 6:
			rock.tween_property(s, "rotation:x", push * pow(-0.66, k), 0.22 if k == 0 else 0.42)
		rock.tween_property(s, "rotation:x", 0.0, 0.4)
