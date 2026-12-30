class_name UiMotion
extends RefCounted

## UiMotion — short tweens on existing UI nodes (panel open, button press, staggered fade-in).
## Animates only what the scene already has (no generated visuals). Every tween keeps
## running while the tree is paused, and nothing here blocks input.

## Reduced motion (SettingsPanel): panels and buttons change at once; camera shake, the alert flash
## and the opening flight are left out too.
static var reduced := false

## Each button press plays TAP and taps the hand; SettingsPanel.apply_saved sets these two once per session.
## (Not a Callable: a lambda kept in a static var crashes Godot when the game quits.)
const TAP := preload("res://game/assets/audio/sfx/tap.wav")
static var audio: AudioManager
static var haptics: HapticsManager

const OPEN_TIME := 0.22
const PRESS_SCALE := 0.94

## Dim fades in; the panel fades and scales up from 0.9 with a slight overshoot.
## Pass a node a Container does not lay out (a full-rect holder): containers reset child scale.
static func pop_in(dim: CanvasItem, panel: Control) -> void:
	if reduced:
		return
	if dim:
		var dim_alpha := dim.modulate.a
		dim.modulate.a = 0.0
		_tween(dim).tween_property(dim, "modulate:a", dim_alpha, OPEN_TIME)
	_keep_pivot_centered(panel)
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.9, 0.9)
	var tw := _tween(panel).set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, OPEN_TIME * 0.8)
	tw.tween_property(panel, "scale", Vector2.ONE, OPEN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Bottom sheet open: dim fades in; holder slides up from below the screen edge.
## Waits one frame so the holder has its laid-out position first.
static func slide_up(dim: CanvasItem, holder: Control) -> void:
	if reduced:
		return
	if dim:
		var dim_alpha := dim.modulate.a
		dim.modulate.a = 0.0
		_tween(dim).tween_property(dim, "modulate:a", dim_alpha, OPEN_TIME)
	holder.modulate.a = 0.0
	await holder.get_tree().process_frame
	if not is_instance_valid(holder):
		return
	var rest_y := holder.position.y
	holder.position.y = rest_y + holder.get_viewport_rect().size.y * 0.35
	var tw := _tween(holder).set_parallel()
	tw.tween_property(holder, "modulate:a", 1.0, OPEN_TIME * 0.8)
	tw.tween_property(holder, "position:y", rest_y, OPEN_TIME * 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Every button under root dips on press and springs back on release. `own_sound`: a button that taps by itself (the sound switch:
## at the press it still has the old setting, so switched on it was silent and switched off it was heard).
static func add_press_feedback(root: Node, own_sound: BaseButton = null) -> void:
	var buttons := root.find_children("*", "BaseButton", true, false)
	if root is BaseButton:
		buttons.append(root)
	for node in buttons:
		var button := node as Control
		_keep_pivot_centered(button)
		button.button_down.connect(func() -> void:
			_scale_to(button, PRESS_SCALE, 0.06)
			if button != own_sound:
				play_tap()
			if is_instance_valid(haptics):
				haptics.light())
		button.button_up.connect(func() -> void: _scale_to(button, 1.0, 0.16))

static func play_tap() -> void:
	if is_instance_valid(audio):
		audio.play_sfx(TAP, 0.0, 1.0, &"UI")

## Items fade in one after another, each back to the alpha it already had.
static func stagger_in(items: Array, step: float = 0.06) -> void:
	if reduced:
		return
	for i in items.size():
		var item := items[i] as CanvasItem
		if item == null:
			continue
		var alpha := item.modulate.a
		item.modulate.a = 0.0
		var tw := _tween(item)
		tw.tween_interval(i * step)
		tw.tween_property(item, "modulate:a", alpha, 0.25)

static func _scale_to(control: Control, s: float, time: float) -> void:
	if reduced:
		return
	if control.has_meta(&"press_tween"):
		var old := control.get_meta(&"press_tween") as Tween
		if old and old.is_valid():
			old.kill()
	var tw := _tween(control)
	tw.tween_property(control, "scale", Vector2(s, s), time).set_trans(Tween.TRANS_BACK if s >= 1.0 else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	control.set_meta(&"press_tween", tw)

static func _keep_pivot_centered(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	control.resized.connect(func() -> void: control.pivot_offset = control.size * 0.5)

static func _tween(node: Node) -> Tween:
	return node.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
