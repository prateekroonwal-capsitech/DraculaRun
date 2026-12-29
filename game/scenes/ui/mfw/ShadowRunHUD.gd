class_name ShadowRunHUD
extends UIController

## In-level HUD (portrait): top bar (~10%: pause, level name, exposure meter), play view (the level;
## taps / drags here move Dracula; only transient labels) and ONE sun control (SunInput):
##   * joystick mode: the play view runs to the bottom edge; its left half moves Dracula, a
##     touch on its right half shows the floating sun stick (SunJoystick);
##   * slider mode: the SunControl strip takes the bottom ~15%, the play view ends above it.
## set_sun_mode() switches instantly; ShadowRunFeature picks the mode (saved setting). Layout is containers + stretch ratios in ShadowRunHUD.tscn; this script
## The SafeArea node is a SafeAreaMargin (ui/common): notch / gesture-bar insets + padding.
## Listens to GameBus for exposure (drives the exposure meter and the burn vignette); everything else is called directly by ShadowRunFeature.
## All non-button controls use MOUSE_FILTER_IGNORE so desktop clicks reach the feature.

signal pause_requested
signal debug_toggle_requested
## Forwarded from SunJoystick: a finger / mouse / Q-E-R-F key started or stopped moving the sun.
signal sun_drag_started
signal sun_drag_ended
## A tap on the chained (auto-sun) seal: spend a Hold the Sun charge.
signal sun_hold_requested
## The context Hide / Leave button was pressed.
signal hide_pressed
## The key he found has landed in the top bar.
signal key_landed

const HIDE_ICON := preload("res://game/assets/sprites/single/ui/move/hide_button.png")
const LEAVE_ICON := preload("res://game/assets/sprites/single/ui/move/leave_button.png")
const KEY_MISSING := Color(0.3, 0.26, 0.4, 0.8)   # a dark key: still to be found

## Show the faint "dbg" button (toggles the F3 overlay). Only ever shown in debug builds.
@export var show_debug_button: bool = false
## Play view stretch ratio per sun mode (top bar 10, strip 15).
@export var play_view_ratio_joystick: float = 90.0
@export var play_view_ratio_slider: float = 75.0
## Show the sun exposure meter in the top bar (fills while Dracula is in sunlight; full = he burns).
@export var show_exposure_meter: bool = true

@onready var _level_label: Label = %LevelLabel
@onready var _pause_button: Button = %PauseButton
@onready var _debug_button: Button = %DebugButton
@onready var _vignette: ColorRect = %BurnVignette
@onready var _meter: ExposureMeter = %ExposureMeter
@onready var _title: Label = %TitleLabel
@onready var _hint: Label = %HintLabel
@onready var _play_view: Control = %PlayView
@onready var _joystick: SunJoystick = %SunJoystick
@onready var _strip: SunControl = %SunControl
@onready var _sun_turns: HBoxContainer = %SunTurns
@onready var _sun_turns_count: Label = %SunTurnsCount
@onready var _hide_button: TextureButton = %HideButton
@onready var _hide_label: Label = %HideLabel
@onready var _keys: HBoxContainer = %Keys
@onready var _key_icon: TextureRect = %KeyIcon
@onready var _keys_count: Label = %KeysCount
@onready var _flying_key: TextureRect = %FlyingKey
@onready var _drops: HBoxContainer = %Drops
@onready var _drop_icon: TextureRect = %DropIcon
@onready var _drops_count: Label = %DropsCount
@onready var _flying_drop: TextureRect = %FlyingDrop

var _bus: Node
var _hint_tween: Tween
var _mode: SunInput.Mode = SunInput.Mode.JOYSTICK
var _controls_enabled: bool = true
var _title_tween: Tween
var _sun_locked: bool = false
var _tutorial_tween: Tween
var _hide_state: int = 0   # 0 none, 1 hide, 2 leave
var _drop_flight: Tween

func inject_services(registry: Node) -> void:
	if not registry:
		return
	super.inject_services(registry)
	_bus = registry.get_service(&"bus") as Node
	if _bus and not _bus.sun_exposure_changed.is_connected(_on_exposure_changed):
		_bus.sun_exposure_changed.connect(_on_exposure_changed)

func _on_ready() -> void:
	UiMotion.add_press_feedback(_pause_button)
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	_debug_button.pressed.connect(func() -> void: debug_toggle_requested.emit())
	_debug_button.visible = show_debug_button and OS.is_debug_build()
	_joystick.play_area = _play_view
	_joystick.keep_out = [_hide_button]
	UiMotion.add_press_feedback(_hide_button)
	_hide_button.pressed.connect(func() -> void: hide_pressed.emit())
	for control: SunInput in [_joystick, _strip]:
		control.drag_started.connect(func() -> void: sun_drag_started.emit())
		control.drag_ended.connect(func() -> void: sun_drag_ended.emit())
	set_sun_mode(_mode)
	_title.hide()
	_hint.modulate.a = 0.0
	_meter.visible = show_exposure_meter
	_on_exposure_changed(0.0)

func _exit_tree() -> void:
	if _bus and _bus.sun_exposure_changed.is_connected(_on_exposure_changed):
		_bus.sun_exposure_changed.disconnect(_on_exposure_changed)

func bind_sun(sun: SunRig) -> void:
	_joystick.bind_sun(sun)
	_strip.bind_sun(sun)

func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	active_sun_input().set_controls_enabled(enabled and not _sun_locked)
	_pause_button.disabled = not enabled
	_hide_button.disabled = not enabled
	if not enabled:
		set_hide_button(0)

## Sun-turn counter in the top bar: "2" or, with a par, "2/3" (amber once over par).
func set_sun_turns(turns: int, par: int) -> void:
	if is_node_ready() and _sun_turns_count.text != "" and turns > 0:
		_sun_turns_count.pivot_offset = _sun_turns_count.size * 0.5
		_sun_turns_count.scale = Vector2(1.35, 1.35)
		_sun_turns_count.create_tween().tween_property(_sun_turns_count, "scale", Vector2.ONE, 0.25) 			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sun_turns_count.text = str(turns) if par <= 0 else "%d/%d" % [turns, par]
	_sun_turns_count.modulate = Color(1.0, 0.62, 0.3) if par > 0 and turns > par else Color.WHITE

## The keys to the crypt in the top bar.
func set_keys(found: int, total: int) -> void:
	_keys.visible = total > 0
	_key_icon.modulate = Color.WHITE if found > 0 else KEY_MISSING
	_keys_count.visible = total > 1
	_keys_count.text = "%d/%d" % [found, total]

## The key he found at `from` (canvas px) flies into the top bar and stays there.
func fly_key(from: Vector2, found: int, total: int) -> void:
	_fly(_flying_key, _key_icon, from, func() -> void:
		set_keys(found, total)
		key_landed.emit())

## The drops of blood under the level's name.
func set_drops(found: int, total: int) -> void:
	_drops.visible = total > 0
	_drops_count.text = "%d/%d" % [found, total]

## A drop flies like the key. If the one before is still on its way, that one counts now.
func fly_drop(from: Vector2, found: int, total: int) -> void:
	if _drop_flight and _drop_flight.is_running():
		_drop_flight.kill()
		set_drops(found - 1, total)
	_drop_flight = _fly(_flying_drop, _drop_icon, from, set_drops.bind(found, total))

## `thing` pops up at `from`, flies onto its icon in the top bar, `landed` changes the number and the icon pops.
func _fly(thing: TextureRect, icon: TextureRect, from: Vector2, landed: Callable) -> Tween:
	if UiMotion.reduced:
		landed.call()
		return null
	var to := icon.get_global_rect()
	thing.position = from - thing.size * 0.5
	thing.scale = Vector2.ONE * 0.4
	thing.show()
	icon.offset_transform_enabled = true   # not `scale`: the row resets that
	icon.offset_transform_scale = Vector2.ONE
	var tw := thing.create_tween()
	tw.tween_property(thing, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.15)
	tw.tween_property(thing, "position", to.get_center() - thing.size * 0.5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(thing, "scale", Vector2.ONE * to.size.x / thing.size.x, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(thing.hide)
	tw.tween_callback(landed)
	tw.tween_property(icon, "offset_transform_scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw

## The context button: 0 hidden, 1 "Hide" (near a hiding spot), 2 "Leave" (hidden). Pops in on a change.
func set_hide_button(hide_state: int) -> void:
	if hide_state == _hide_state:
		return
	_hide_state = hide_state
	_hide_button.visible = hide_state != 0
	if hide_state == 0:
		return
	_hide_button.texture_normal = HIDE_ICON if hide_state == 1 else LEAVE_ICON
	_hide_label.text = "Hide" if hide_state == 1 else "Leave"
	_hide_button.scale = Vector2(0.6, 0.6)
	_hide_button.create_tween().tween_property(_hide_button, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func get_hide_button() -> TextureButton:
	return _hide_button

func show_sun_turns(on: bool) -> void:
	_sun_turns.visible = on

func set_level_title(title: String, number: int) -> void:
	_level_label.text = "%d · %s" % [number, title]
	_fit_level_label()
	if not _level_label.resized.is_connected(_fit_level_label):
		_level_label.resized.connect(_fit_level_label)

## Long level names get smaller type instead of a cut-off end.
func _fit_level_label() -> void:
	var font := _level_label.get_theme_font("font")
	var pt := 46
	while pt > 28 and font.get_string_size(_level_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x > _level_label.size.x - 16.0:
		pt -= 2
	if _level_label.get_theme_font_size("font_size") != pt:
		_level_label.add_theme_font_size_override("font_size", pt)

## True when a viewport position is inside the play view and not on the sun control (in
## joystick mode: the left half; taps / drags elsewhere are ignored).
func is_in_play_view(viewport_pos: Vector2) -> bool:
	return _play_view.get_global_rect().has_point(viewport_pos) and not active_sun_input().contains(viewport_pos)

func get_play_view_rect() -> Rect2:
	return _play_view.get_global_rect() if _play_view else get_viewport().get_visible_rect()

func get_joystick() -> SunJoystick:
	return _joystick

func get_strip() -> SunControl:
	return _strip

## Swapped sides: the sun stick on the left half, walking on the right, the Hide button mirrored.
func set_swapped(on: bool) -> void:
	_joystick.left_handed = on
	var inner := minf(absf(_hide_button.offset_left), absf(_hide_button.offset_right))
	var outer := maxf(absf(_hide_button.offset_left), absf(_hide_button.offset_right))
	_hide_button.anchor_left = 0.0 if on else 1.0
	_hide_button.anchor_right = _hide_button.anchor_left
	_hide_button.offset_left = inner if on else -outer
	_hide_button.offset_right = outer if on else -inner

func active_sun_input() -> SunInput:
	return _joystick if _mode == SunInput.Mode.JOYSTICK else _strip

func get_sun_mode() -> SunInput.Mode:
	return _mode

## Show / enable one sun control, hide / disable the other, and resize the play view.
func set_sun_mode(mode: SunInput.Mode) -> void:
	_mode = mode
	var joystick := mode == SunInput.Mode.JOYSTICK
	var off: SunInput = _strip if joystick else _joystick
	off.set_controls_enabled(false)   # ends a held interaction (emits drag_ended)
	off.visible = false
	_joystick.visible = joystick
	_strip.visible = not joystick
	_play_view.size_flags_stretch_ratio = play_view_ratio_joystick if joystick else play_view_ratio_slider
	active_sun_input().set_controls_enabled(_controls_enabled and not _sun_locked)

## The level's sun runs by itself: chain the sun controls (they still show the sun's angle)
## and stop them reading input.
## show_lock false: the sun is off with no chained seal on screen (lessons before the sun).
func set_sun_locked(locked: bool, show_lock: bool = true) -> void:
	_sun_locked = locked
	for control: SunInput in [_joystick, _strip]:
		var lock := control.get_node_or_null("SunLock") as SunLock
		if lock:
			lock.visible = locked and show_lock
	active_sun_input().set_controls_enabled(_controls_enabled and not locked)

## Hold the Sun: charges left (shown on the chain) / the hold is running.
func set_sun_holds(left: int) -> void:
	for control: SunInput in [_joystick, _strip]:
		var lock := control.get_node_or_null("SunLock") as SunLock
		if lock:
			lock.holds_left = left

func set_sun_held(seconds_left: float) -> void:
	var lock := active_sun_input().get_node_or_null("SunLock") as SunLock
	if lock:
		lock.set_held(seconds_left)

var _last_hold_tap: int = -1000

func _input(event: InputEvent) -> void:
	# A press on the chained seal asks for Hold the Sun (touch and its emulated mouse click
	# arrive both: the second within 250 ms is ignored).
	if not _sun_locked or not _controls_enabled:
		return
	if _pause_button.is_pressed() or _hide_button.is_pressed():   # another finger pressed a button first
		return
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) or		(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if pressed and active_sun_input().is_visible_in_tree() and _locked_area_has(event.position):
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() - _last_hold_tap > 250:
			_last_hold_tap = Time.get_ticks_msec()
			sun_hold_requested.emit()

func _locked_area_has(viewport_pos: Vector2) -> bool:
	var lock := active_sun_input().get_node_or_null("SunLock") as Control
	return lock != null and lock.is_visible_in_tree() and lock.get_global_rect().has_point(viewport_pos)

func is_sun_locked() -> bool:
	return _sun_locked

## Countdown on the chained control: seconds until the sun's next move, or moving now.
func set_sun_countdown(seconds_left: float, moving: bool) -> void:
	var lock := active_sun_input().get_node_or_null("SunLock") as SunLock
	if lock:
		lock.set_countdown(seconds_left, moving)

## Shows tutorial lines one after another in the hint banner, `seconds` each.
func show_tutorial(lines: PackedStringArray, seconds: float) -> void:
	if _tutorial_tween:
		_tutorial_tween.kill()
	_tutorial_tween = create_tween()
	_tutorial_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for line in lines:
		_tutorial_tween.tween_callback(show_hint.bind(line, seconds - 0.65))
		_tutorial_tween.tween_interval(seconds)

func play_sun_blocked() -> void:
	active_sun_input().play_blocked()

func show_title(text: String, seconds: float) -> void:
	_title.text = text
	_title.show()
	_title.modulate.a = 1.0
	if _title_tween:
		_title_tween.kill()
	_title_tween = create_tween()   # waits while a story card pauses the game, like the camera's flight
	_title_tween.tween_interval(seconds)
	_title_tween.tween_property(_title, "modulate:a", 0.0, 0.4)
	_title_tween.tween_callback(_title.hide)

## Moves the title up if it would cover what is at `y` (canvas px): on a tablet the crypt door reaches higher.
func keep_title_above(y: float) -> void:
	var middle := _title.get_global_rect().get_center().y
	_title.position.y += minf(y - _title.get_theme_font_size(&"font_size") * 0.55 - middle, 0.0)

## An empty text fades the last one out.
func show_hint(text: String, seconds: float = 3.5) -> void:
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if text != "":
		_hint.text = text
		_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.25)
		_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)

func _on_exposure_changed(value: float) -> void:
	if not is_node_ready():
		return
	_burn_strength = clampf(value / 100.0, 0.0, 1.0)
	_apply_vignette()
	_meter.set_value(value)

const BURN_TINT := Color(1.0, 0.36, 0.05)
const ALERT_TINT := Color(0.85, 0.05, 0.08)
var _burn_strength := 0.0
var _alert_strength := 0.0
var _alert_tween: Tween

## A guard has seen him: the screen edge flashes red, then fades (same vignette as the burn).
func flash_alert() -> void:
	if UiMotion.reduced:
		return
	if _alert_tween:
		_alert_tween.kill()
	_alert_tween = create_tween()
	# Edges only, briefly: a full-screen red reads as damage, not "seen".
	_alert_tween.tween_method(_set_alert, 0.0, 0.42, 0.06)
	_alert_tween.tween_method(_set_alert, 0.42, 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _set_alert(v: float) -> void:
	_alert_strength = v
	_apply_vignette()

## Behind the loading curtain: draws the (invisible) vignette for a moment, so its shader is ready.
func warm_vignette() -> void:
	_vignette.visible = true
	await get_tree().create_timer(0.3).timeout
	_apply_vignette()

func _apply_vignette() -> void:
	var mat := _vignette.material as ShaderMaterial
	var alert := _alert_strength > _burn_strength
	mat.set_shader_parameter("tint", ALERT_TINT if alert else BURN_TINT)
	mat.set_shader_parameter("strength", maxf(_alert_strength, _burn_strength))
	# Unseen it still painted the whole screen every frame: 3.4 ms on a Snapdragon 720G.
	_vignette.visible = maxf(_alert_strength, _burn_strength) > 0.004
