class_name Owl
extends PassBy

## An owl asleep on its branch. It opens its eyes when Dracula comes near, hoots, and looks after him.

enum { LEFT, AHEAD, RIGHT, SHUT }

@export var sprite: Sprite3D

var _him: Node3D

func _ready() -> void:
	super()
	sprite.frame = SHUT
	set_process(false)
	body_exited.connect(func(_b: Node3D) -> void:
		set_process(false)
		sprite.frame = SHUT)

func _on_near(dracula: Node3D) -> void:
	_him = dracula
	set_process(true)
	super(dracula)

func _answer(_dracula: Node3D) -> void:
	if not UiMotion.reduced:
		var hop := create_tween()
		hop.tween_property(sprite, "scale", Vector3(0.92, 1.12, 1.0), 0.09)
		hop.tween_property(sprite, "scale", Vector3.ONE, 0.16)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var side := camera.global_basis.x.dot(_him.global_position - global_position)
	var blink := Time.get_ticks_msec() % 2900 < 130
	sprite.frame = SHUT if blink else LEFT if side < -0.9 else RIGHT if side > 0.9 else AHEAD
