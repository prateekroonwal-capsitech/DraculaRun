class_name TutorialCoach
extends Node

## TutorialCoach — teaches by doing (created by ShadowRunFeature in every level).
##
## Every level: while the player turns the sun, an arrow lies on the ground at Dracula's feet
## pointing the way shadows fall, so turning the dial visibly swings the shadows.
##
## Hands-on levels (ShadowLevel.hands_on_tutorial, first play only): a ghost finger shows each
## move and the coach waits until the player has done it.
##   1. "Turn the sun."           finger drags across the sun control; done after one real sun turn.
##   2. "Drag Dracula ..."        finger drags up from Dracula; done when he has walked 3 m.
##   3. "Reach the crypt ..."     closing line, then the coach only keeps the arrow.
## Pausable: it waits while the act card or the pause panel is open.

const FINGER := preload("res://game/assets/sprites/single/ui/tutorial/finger.svg")
const ARROW := preload("res://game/assets/sprites/single/ui/tutorial/shadow_arrow.svg")
const FINGER_TIP := Vector2(46, 10)     # fingertip inside finger.svg (px)
const WALK_DONE_M := 3.0

var _feature: ShadowRunFeature
var _step := -1                         # -1 off, 0 waiting for the intro, 1 turn the sun, 2 drag Dracula
var _turns_at_step := 0
var _walk_from := Vector3.ZERO
var _finger: TextureRect
var _finger_tween: Tween
var _arrow: Sprite3D
var _arrow_on := false

func setup(feature: ShadowRunFeature, hands_on: bool) -> void:
	_feature = feature
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_arrow = Sprite3D.new()
	_arrow.texture = ARROW
	_arrow.pixel_size = 2.2 / 256.0           # 2.2 m long on the ground
	_arrow.shaded = false
	_arrow.transparent = true
	_arrow.double_sided = true
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.modulate.a = 0.0
	_arrow.visible = false
	feature.level.add_child(_arrow)
	feature.hud.sun_drag_started.connect(func() -> void: _arrow_on = true)
	feature.hud.sun_drag_ended.connect(func() -> void: _arrow_on = false)
	if hands_on:
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		_finger = TextureRect.new()
		_finger.texture = FINGER
		_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_finger.modulate.a = 0.0
		layer.add_child(_finger)
		_step = 0

func _process(delta: float) -> void:
	_update_arrow(delta)
	match _step:
		0:
			if _feature.state == ShadowRunFeature.LevelState.PLAYING and not _feature.run_camera.is_intro_playing():
				_begin(1)
		1:
			if _feature.sun_turns() > _turns_at_step:
				_begin(2)
		2:
			var p := _feature.dracula.global_position
			if Vector2(p.x - _walk_from.x, p.z - _walk_from.z).length() >= WALK_DONE_M:
				_finish()

func _begin(step: int) -> void:
	_step = step
	_turns_at_step = _feature.sun_turns()
	_walk_from = _feature.dracula.global_position
	if step == 1:
		_feature.hud.show_hint("Turn the sun: drag across the sun control.", 600.0)
		_arrow_on = true          # show where shadows fall before the first touch
	else:
		_arrow_on = false
		_feature.hud.show_hint("The shadows moved. Drag Dracula through the shade.", 600.0)
	_loop_finger()

func _finish() -> void:
	_step = -1
	_feature.hud.show_hint("Reach the crypt. Keep to the shade.", 4.0)
	if _finger_tween:
		_finger_tween.kill()
	_finger.hide()

## Ghost finger: fade in, drag along the move, fade out, repeat. Positions are re-read every
## loop, so it follows the camera and the active sun control (dial or strip).
func _loop_finger() -> void:
	if _finger_tween:
		_finger_tween.kill()
	var from: Vector2
	var to: Vector2
	if _step == 1:
		var r := _feature.hud.active_sun_input().get_global_rect()
		from = r.get_center() - Vector2(r.size.x * 0.25, 0.0)
		to = r.get_center() + Vector2(r.size.x * 0.25, -r.size.y * 0.1)
	else:
		from = _feature.run_camera.unproject_position(_feature.dracula.global_position)
		to = from + Vector2(0.0, -_feature.get_viewport().get_visible_rect().size.y * 0.18)
	_finger.position = from - FINGER_TIP
	_finger_tween = create_tween()
	_finger_tween.tween_property(_finger, "modulate:a", 0.9, 0.25)
	_finger_tween.tween_property(_finger, "position", to - FINGER_TIP, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_finger_tween.tween_property(_finger, "modulate:a", 0.0, 0.25)
	_finger_tween.tween_interval(0.5)
	_finger_tween.finished.connect(func() -> void:
		if _step >= 1:
			_loop_finger())

## Arrow at Dracula's feet along the shadow direction (away from the sun), faded in while the
## sun is being turned.
func _update_arrow(delta: float) -> void:
	var target := 0.85 if _arrow_on else 0.0
	_arrow.modulate.a = move_toward(_arrow.modulate.a, target, delta * 4.0)
	_arrow.visible = _arrow.modulate.a > 0.01
	if not _arrow.visible:
		return
	var sun := _feature.sun_rig.get_toward_sun()
	var d := Vector3(-sun.x, 0.0, -sun.z)
	if d.length_squared() < 0.0001:
		return
	d = d.normalized()
	var up := Vector3.UP
	var basis := Basis(d.cross(up), d, up)     # sprite Y (arrow tip) along the shadows, face up
	_arrow.global_transform = Transform3D(basis, _feature.dracula.global_position + d * 1.6 + Vector3(0.0, 0.04, 0.0))
