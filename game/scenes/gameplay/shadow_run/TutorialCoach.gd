class_name TutorialCoach
extends Node

## TutorialCoach — teaches by doing (created by ShadowRunFeature in every level).
##
## Hands-on levels (ShadowLevel.hands_on_tutorial, first play only): a ghost finger shows each
## move and the coach waits until the player has done it.
##   1. "Turn the sun."           finger drags across the sun control; done after one real sun turn.
##   2. "Drag Dracula ..."        finger drags up from Dracula; done when he has walked 3 m.
##   3. "Reach the crypt ..."     closing line, then the coach is done.
## Pausable: it waits while the act card or the pause panel is open.

const FINGER := preload("res://game/assets/sprites/single/ui/tutorial/finger.svg")
const FINGER_TIP := Vector2(46, 10)     # fingertip inside finger.svg (px)
const WALK_DONE_M := 3.0

var _feature: ShadowRunFeature
var _step := -1                         # -1 off, 0 waiting for the intro, 1 turn the sun, 2 drag Dracula
var _turns_at_step := 0
var _walk_from := Vector3.ZERO
var _finger: TextureRect
var _finger_tween: Tween

func setup(feature: ShadowRunFeature, hands_on: bool) -> void:
	_feature = feature
	process_mode = Node.PROCESS_MODE_PAUSABLE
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

func _process(_delta: float) -> void:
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
	else:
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
