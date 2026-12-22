class_name LoadingScreen
extends CanvasLayer

## LoadingScreen — Seamless transition overlay between scenes.
## Covers loading, shader warm-up, and shade grid initialization to prevent flashes/jitter.

signal faded_in
signal faded_out

@onready var _fader: Control = %Fader
@onready var _content: Control = %Content
@onready var _level_number_label: Label = %LevelNumberLabel
@onready var _level_name_label: Label = %LevelNameLabel
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _level_picture: TextureRect = %LevelPicture
@onready var _frame: TextureRect = %Frame
@onready var _logo: TextureRect = %Logo

var _tween: Tween

func _ready() -> void:
	layer = 120   # Covers all other CanvasLayers, UI stack, and HUD
	# The new scene may pause the tree (act card, pause) while we fade: a pausable fade then
	# never finishes, the curtain stays up and SceneManager stays "loading" until a restart.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_nodes()
	visible = false
	if _fader:
		_fader.modulate.a = 0.0

func _resolve_nodes() -> void:
	if _fader == null:
		_fader = get_node_or_null("Fader") as Control
	if _content == null and _fader:
		_content = _fader.get_node_or_null("Content") as Control
	if _level_number_label == null and _fader:
		_level_number_label = _fader.get_node_or_null("Content/VBoxContainer/LevelNumberLabel") as Label
	if _level_name_label == null and _fader:
		_level_name_label = _fader.get_node_or_null("Content/VBoxContainer/LevelNameLabel") as Label
	if _progress_bar == null and _fader:
		_progress_bar = _fader.get_node_or_null("Content/VBoxContainer/ProgressBar") as ProgressBar
	if _level_picture == null and _fader:
		_level_picture = _fader.get_node_or_null("Content/VBoxContainer/Picture/LevelPicture") as TextureRect
		_frame = _fader.get_node_or_null("Content/VBoxContainer/Picture/Frame") as TextureRect
		_logo = _fader.get_node_or_null("Content/VBoxContainer/Picture/Logo") as TextureRect

## Level number, name and picture; with no picture (going to the menu) the logo shows instead.
func set_level_info(number_text: String, name_text: String, picture: Texture2D = null) -> void:
	_resolve_nodes()
	if _level_picture:
		_level_picture.texture = picture
		_frame.visible = picture != null
		_logo.visible = picture == null
	if _level_number_label:
		_level_number_label.text = number_text
	if _level_name_label:
		_level_name_label.text = name_text
	if _progress_bar:
		_progress_bar.value = 0.0

func set_progress(progress: float) -> void:
	_resolve_nodes()
	if _progress_bar:
		_progress_bar.value = clampf(progress * 100.0, 0.0, 100.0)

func fade_in(duration: float = 0.2) -> void:
	if not is_inside_tree():
		await tree_entered
	_resolve_nodes()
	visible = true
	if _fader:
		_fader.mouse_filter = Control.MOUSE_FILTER_STOP
	print("[STARTUP %dms] LoadingScreen.fade_in: duration=%.2f" % [Time.get_ticks_msec(), duration])
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if _fader:
		var tw := _tween.tween_property(_fader, "modulate:a", 1.0, duration)
		if tw:
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _tween.finished
	print("[STARTUP %dms] LoadingScreen.fade_in: completed!" % Time.get_ticks_msec())
	faded_in.emit()

func fade_out(duration: float = 0.25) -> void:
	if not is_inside_tree():
		await tree_entered
	_resolve_nodes()
	print("[STARTUP %dms] LoadingScreen.fade_out: duration=%.2f" % [Time.get_ticks_msec(), duration])
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if _fader:
		var tw := _tween.tween_property(_fader, "modulate:a", 0.0, duration)
		if tw:
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _tween.finished
	visible = false
	if _fader:
		_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	print("[STARTUP %dms] LoadingScreen.fade_out: completed (visible=false)" % Time.get_ticks_msec())
	faded_out.emit()
