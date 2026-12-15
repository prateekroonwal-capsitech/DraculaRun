class_name SunJoystick
extends SunInput

## SunJoystick — the floating sun stick (SunInput "joystick" mode; the slider strip is the
## other mode). The screen is split: the left half moves Dracula (MoveStick), the right half
## turns the sun. A touch that starts on the right half of the play view shows the gold stick
## where the thumb landed. The sun follows the thumb directly, like turning a dial: sliding
## right / left turns the azimuth, up raises the sun (short shadows), down lowers it (long
## shadows), by as much as the thumb moved; when the thumb stops, the sun stops. (It used to
## be a rate stick, where a push set a turning speed: new players kept overshooting.) The
## ring follows a thumb that slides past its edge, so a long slide keeps turning. Letting go
## hides the stick and the sun stays where it is. Q/E and R/F turn the sun from the keyboard.
## Exposure guard: the rig stops the sun at the last safe angle; the stick flashes red.
##
## Touch arbitration: a touch that STARTS on the sun half belongs to the sun until it lifts
## (consumed in _input(), so the play view never sees it); other touches stay free for
## movement, so two thumbs work. drag_started / drag_ended bracket every sun interaction.

@export_group("Feel")
## Degrees the sun turns per pixel the thumb slides (1080-wide base): a level's whole
## azimuth range (about 120°) is a 400 px slide, its elevation range (about 25°) 210 px.
@export var azimuth_per_px: float = 0.3
@export var elevation_per_px: float = 0.12
## Knob travel from the centre, px (1080-wide base); past it the ring follows the thumb.
@export var radius: float = 160.0
## Q/E and R/F speeds in °/s.
@export var key_azimuth_speed: float = 180.0
@export var key_elevation_speed: float = 180.0

@export_group("Layout")
## Mirror: the sun on the left half, movement on the right.
@export var left_handed: bool = false

@export_group("Blocked feedback")
@export var blocked_color: Color = Color(1.0, 0.25, 0.2)
@export var shake_pixels: float = 10.0
@export var shake_time: float = 0.3

## The play view (set by ShadowRunHUD): only touches inside it can grab the stick.
var play_area: Control
## Buttons on the sun half (the Hide button): a touch on a visible one is never the stick's.
var keep_out: Array[Control] = []

@onready var _ring: TextureRect = $Ring
@onready var _knob: TextureRect = $Knob

var _enabled: bool = true
var _touch: int = -99          # owning touch index (-1 = mouse), -99 = none
var _key_dragging: bool = false
var _center := Vector2.ZERO    # where the thumb landed, local px
var _finger := Vector2.ZERO   # the thumb, local px (unclamped)
var _tween: Tween
var _fx_tween: Tween

func set_controls_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled and is_dragging():
		_touch = -99
		_key_dragging = false
		_hide_stick()
		drag_ended.emit()
	set_process_input(enabled)

func is_dragging() -> bool:
	return _touch != -99 or _key_dragging

## True when a viewport position is on the sun half of the play view.
func contains(viewport_pos: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var area := play_area.get_global_rect() if play_area else get_viewport().get_visible_rect()
	if not area.has_point(viewport_pos):
		return false
	for c in keep_out:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(viewport_pos):
			return false
	var mid := area.get_center().x
	return viewport_pos.x < mid if left_handed else viewport_pos.x >= mid

## The guard refused a sun move: the stick flashes red and shakes.
func play_blocked() -> void:
	if _fx_tween and _fx_tween.is_valid():
		return
	_fx_tween = create_tween()
	_fx_tween.tween_method(_set_fx, 1.0, 0.0, shake_time)

func _on_ready() -> void:
	process_priority = -100   # run before SunRig (-50), so the target is fresh each frame
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	_knob.visible = false
	set_process(false)
	set_process_input(true)

# ── Input ─────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not _enabled or _sun == null or not is_visible_in_tree():   # hidden mode never reads input
		return
	if event is InputEventKey:
		if event.is_action("sun_left") or event.is_action("sun_right") or event.is_action("sun_up") or event.is_action("sun_down"):
			if event.is_pressed() and not _key_dragging:
				_key_dragging = true
				if _touch == -99:
					drag_started.emit()
			set_process(true)
		return
	# Ignore mouse<->touch emulation duplicates; real touch and real mouse are handled below.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _touch == -99 and contains(st.position):
			_grab(st.index, st.position)
		elif not st.pressed and st.index == _touch:
			_let_go()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch:
			_follow(sd.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed and _touch == -99 and contains(mb.position):
			_grab(-1, mb.position)
		elif not mb.pressed and _touch == -1:
			_let_go()
	elif event is InputEventMouseMotion and _touch == -1:
		_follow((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()

## Test hooks: the same grab / move / release path a finger takes.
func press_at(viewport_pos: Vector2) -> void:
	if _enabled and _sun and _touch == -99 and contains(viewport_pos):
		_grab(TEST_TOUCH, viewport_pos)

func move_to(viewport_pos: Vector2) -> void:
	if _touch != -99:
		_follow(viewport_pos)

func release() -> void:
	if _touch != -99:
		_let_go()

## Test hook: where to move the thumb next (viewport px) to turn the sun toward (azimuth,
## elevation), at most STEER_STEP px per call. Call it every frame while held.
func steer_toward(azimuth: float, elevation: float) -> Vector2:
	var want := Vector2((azimuth - _sun.target_azimuth) / azimuth_per_px, -(elevation - _sun.target_elevation) / elevation_per_px)
	return get_global_transform_with_canvas() * (_finger + want.limit_length(STEER_STEP))

## Thumb travel per steer_toward() call, px.
const STEER_STEP := 12.0

func _grab(index: int, viewport_pos: Vector2) -> void:
	var first := not is_dragging()
	_touch = index
	_center = _to_local(viewport_pos)
	_finger = _center
	get_viewport().set_input_as_handled()
	_show_stick()
	if first:
		drag_started.emit()
	set_process(true)

func _let_go() -> void:
	_touch = -99
	get_viewport().set_input_as_handled()
	_hide_stick()
	if not _key_dragging:
		drag_ended.emit()

func _follow(viewport_pos: Vector2) -> void:
	var to := _to_local(viewport_pos)
	var moved := to - _finger
	_finger = to
	if _sun:
		_sun.nudge_target(moved.x * azimuth_per_px, -moved.y * elevation_per_px)
	var off := _finger - _center
	if off.length() > radius:
		_center = _finger - off.normalized() * radius   # the ring follows the thumb
	_place_parts()

# ── Steering ──────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _sun == null:
		set_process(false)
		return
	var d_az := Input.get_axis("sun_left", "sun_right") * key_azimuth_speed * delta
	var d_el := Input.get_axis("sun_down", "sun_up") * key_elevation_speed * delta
	if _key_dragging and is_zero_approx(d_az) and is_zero_approx(d_el):
		_key_dragging = false
		if _touch == -99:
			drag_ended.emit()
	if _key_dragging:
		_sun.nudge_target(d_az, d_el)
	if not is_dragging():
		set_process(false)

# ── Visuals ───────────────────────────────────────────────────────────────

func _show_stick() -> void:
	_place_parts()
	_ring.visible = true
	_knob.visible = true
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.08)

func _hide_stick() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_tween.tween_callback(func() -> void:
		if _touch == -99:
			_ring.visible = false
			_knob.visible = false
		modulate.a = 1.0)

func _place_parts() -> void:
	_ring.position = _center - _ring.size * 0.5
	_knob.position = _finger - _knob.size * 0.5

func _set_fx(k: float) -> void:
	var tint := Color.WHITE.lerp(blocked_color, k)
	_ring.self_modulate = tint
	_knob.self_modulate = tint
	var shake := Vector2(sin(k * 40.0) * shake_pixels * k, 0.0)
	_ring.position = _center - _ring.size * 0.5 + shake

func _to_local(viewport_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_pos
