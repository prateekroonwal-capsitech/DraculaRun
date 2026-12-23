class_name SettingsPanel
extends UIController

## Settings sheet, opened from Pause and from the map. Each row is one button that shows its state;
## a tap changes, applies and saves it at once. The opener calls setup() right after pushing it.
## In a level ShadowRunFeature listens to `changed` for the two that move controls.

signal changed

const MUTE_KEY := "sound_muted"
const HAPTICS_OFF_KEY := "haptics_off"
const REDUCED_MOTION_KEY := "reduced_motion"
const SWAP_SIDES_KEY := "swap_sides"

@onready var sound: Button = %SoundRow
@onready var vibration: Button = %VibrationRow
@onready var calm: Button = %MotionRow
@onready var sun_control: Button = %SunControlRow
@onready var sides: Button = %SidesRow
@onready var _done: Button = %DoneButton

var _save: SaveManager

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	_done.pressed.connect(close)
	_done.grab_focus.call_deferred()

func setup(save: SaveManager, haptics: HapticsManager) -> void:
	_save = save
	_bind(sound, ["Off", "On"], not _audio.is_muted(), func(on: bool) -> void:
		_audio.mute(not on)
		_store(MUTE_KEY, not on))
	_bind(vibration, ["Off", "On"], haptics.is_enabled(), func(on: bool) -> void:
		haptics.set_enabled(on)
		haptics.light()
		_store(HAPTICS_OFF_KEY, not on))
	_bind(calm, ["Off", "On"], UiMotion.reduced, func(on: bool) -> void:
		UiMotion.reduced = on
		_store(REDUCED_MOTION_KEY, on))
	var slider: String = SunInput.MODE_KEYS[SunInput.Mode.SLIDER]
	_bind(sun_control, ["Stick", "Slider"], _save.get_value(ShadowRunFeature.SUN_MODE_KEY, "") == slider, func(on: bool) -> void:
		_store(ShadowRunFeature.SUN_MODE_KEY, slider if on else SunInput.MODE_KEYS[SunInput.Mode.JOYSTICK]))
	_bind(sides, ["Left thumb", "Right thumb"], bool(_save.get_value(SWAP_SIDES_KEY, false)), func(on: bool) -> void:
		_store(SWAP_SIDES_KEY, on))
	for choice: Button in [sun_control, sides]:   # neither answer is "on": no highlight
		choice.add_theme_stylebox_override("pressed", choice.get_theme_stylebox("normal"))
		choice.add_theme_color_override("font_pressed_color", choice.get_theme_color("font_color"))

## What must hold from the start of the session; the map calls it (every session passes it).
static func apply_saved(save: SaveManager, audio: AudioManager, haptics: HapticsManager) -> void:
	audio.mute(bool(save.get_value(MUTE_KEY, false)))
	haptics.set_enabled(not bool(save.get_value(HAPTICS_OFF_KEY, false)))
	UiMotion.reduced = bool(save.get_value(REDUCED_MOTION_KEY, false))

func _bind(row: Button, texts: Array[String], on: bool, apply: Callable) -> void:
	row.set_pressed_no_signal(on)
	row.text = texts[int(on)]
	row.toggled.connect(func(now: bool) -> void:
		row.text = texts[int(now)]
		apply.call(now))

func _store(key: String, value: Variant) -> void:
	_save.set_value(key, value)
	_save.save_game()
	changed.emit()
