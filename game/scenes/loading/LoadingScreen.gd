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

const LAYER := 120         # covers all other CanvasLayers, UI stack, and HUD
const UNDER_SHEETS := 99   # UIManager's sheets are on 100
const SHEET_ROOM := 340.0  # px; logo and bar move up by half of it, so that a sheet leaves the bar in sight on the shortest screens too

var _tween: Tween

func _ready() -> void:
	layer = LAYER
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

## A sheet can lie on this screen (the terms at the first launch): logo and bar make room for it, and go back when it is gone.
func set_under_sheet(on: bool) -> void:
	layer = UNDER_SHEETS if on else LAYER
	create_tween().tween_property(_content, "offset_bottom", -SHEET_ROOM if on else 0.0, 0.0 if UiMotion.reduced else 0.3) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func fade_in(duration: float = 0.2) -> void:
	if not is_node_ready():
		await ready
	_resolve_nodes()
	visible = true
	if _fader:
		_fader.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if _fader:
		var tw := _tween.tween_property(_fader, "modulate:a", 1.0, duration)
		if tw:
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _tween.finished
	faded_in.emit()

func fade_out(duration: float = 0.25) -> void:
	if not is_node_ready():
		await ready
	_resolve_nodes()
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
	faded_out.emit()
