class_name SettingsPanel
extends UIController

## Settings sheet, opened from Pause and from the map. Each row is one button that shows its state (a tap changes,
## applies and saves it at once) or a volume slider: all the way left is off, there is no sound switch. The opener calls setup() right after pushing it.
## In a level ShadowRunFeature listens to `changed` for the sun control.

signal changed

const CREDITS_PANEL := preload("res://game/scenes/ui/mfw/CreditsPanel.tscn")
const OLD_MUTE_KEY := "sound_muted"   # the sound switch of versions before 2026-12-31
const MUSIC_KEY := "music_volume"
const SOUNDS_KEY := "sounds_volume"
const HAPTICS_OFF_KEY := "haptics_off"
const REDUCED_MOTION_KEY := "reduced_motion"

@onready var music: HSlider = %MusicSlider
@onready var sounds: HSlider = %SoundsSlider
@onready var vibration: Button = %VibrationRow
@onready var calm: Button = %MotionRow
@onready var sun_control: Button = %SunControlRow
@onready var _done: Button = %DoneButton

var _save: SaveManager

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	%CreditsButton.pressed.connect(func() -> void: _ui_manager.push_packed(CREDITS_PANEL))
	_done.pressed.connect(close)
	_done.grab_focus.call_deferred()

func setup(save: SaveManager, haptics: HapticsManager) -> void:
	_save = save
	_slide(music, MUSIC_KEY, _audio.set_music_volume)
	_slide(sounds, SOUNDS_KEY, _audio.set_sfx_volume)
	sounds.drag_ended.connect(func(_moved: bool) -> void: UiMotion.play_tap())   # so loud it is now
	_bind(vibration, [tr("Off"), tr("On")], haptics.is_enabled(), func(on: bool) -> void:
		haptics.set_enabled(on)
		haptics.light()
		_store(HAPTICS_OFF_KEY, not on))
	_bind(calm, [tr("Off"), tr("On")], UiMotion.reduced, func(on: bool) -> void:
		UiMotion.reduced = on
		_store(REDUCED_MOTION_KEY, on))
	var slider: String = SunInput.MODE_KEYS[SunInput.Mode.SLIDER]
	_bind(sun_control, [tr("Stick"), tr("Slider")], _save.get_value(SunInput.SUN_MODE_KEY, "") == slider, func(on: bool) -> void:
		_store(SunInput.SUN_MODE_KEY, slider if on else SunInput.MODE_KEYS[SunInput.Mode.JOYSTICK]))
	# neither answer is "on": no highlight
	sun_control.add_theme_stylebox_override("pressed", sun_control.get_theme_stylebox("normal"))
	sun_control.add_theme_color_override("font_pressed_color", sun_control.get_theme_color("font_color"))

## What must hold from the start of the session; the map calls it (every session passes it).
static func apply_saved(save: SaveManager, audio: AudioManager, haptics: HapticsManager) -> void:
	if save.get_value(OLD_MUTE_KEY, false):   # he had switched the sound off: it stays off, and the sliders show it
		save.set_value(MUSIC_KEY, 0.0)
		save.set_value(SOUNDS_KEY, 0.0)
		save.delete_value(OLD_MUTE_KEY)
		save.save_game()
	audio.set_music_volume(float(save.get_value(MUSIC_KEY, 1.0)))
	audio.set_sfx_volume(float(save.get_value(SOUNDS_KEY, 1.0)))
	haptics.set_enabled(not bool(save.get_value(HAPTICS_OFF_KEY, false)))
	UiMotion.audio = audio
	UiMotion.haptics = haptics
	UiMotion.reduced = bool(save.get_value(REDUCED_MOTION_KEY, false))

func _bind(row: Button, texts: Array[String], on: bool, apply: Callable) -> void:
	row.set_pressed_no_signal(on)
	row.text = texts[int(on)]
	row.toggled.connect(func(now: bool) -> void:
		row.text = texts[int(now)]
		apply.call(now))

## Heard while it moves, written to disk when it is let go.
func _slide(bar: HSlider, key: String, apply: Callable) -> void:
	bar.set_value_no_signal(float(_save.get_value(key, 1.0)))
	bar.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		_save.set_value(key, v))
	bar.drag_ended.connect(func(_moved: bool) -> void: _save.save_game())

func _store(key: String, value: Variant) -> void:
	_save.set_value(key, value)
	_save.save_game()
	changed.emit()
