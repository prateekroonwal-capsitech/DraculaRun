class_name RenderScaler
extends Node

## Fits the 3D picture's sharpness to the phone, so that it holds 60 fps or more. ShadowRunFeature adds one per level
## on phones. The picture is a small view of its own, and the window only stretches it over the screen, behind the HUD.
## Not the window's own scaling_3d_scale: with that Godot corrects the colours in a second pass over every pixel of the
## screen, and a frame of level 1 took a Samsung M20's graphics chip 48 ms instead of 29 (2026-12-24).
## calibrate() finds the setting once per session, behind the first loading curtain; nothing is saved. In
## play it only goes down: a quiet street looks like spare time, and a sharper picture then drops frames in the action.
## There is no way back, so slowness has to last: every window adds how late it was to a debt, on-time windows pay it
## off, and only a full debt changes anything.
## A late frame counts only if the graphics chip worked for at least half of it. If not, something else held it back
## and a softer picture can't help: 45 fps on a vivo X300 with 4 ms of graphics work was taken for a slow phone
## (2026-12-24). Graphics time alone would mislead as well: a phone with time to spare lowers its clock.
## The frame rate is never limited, here or anywhere else, and Android frame pacing is off in the project settings: on
## that phone, whose screen moves between 60, 90 and 120 Hz, they made 45 fps out of 60, and 20 or 15 out of 30.
## No phone gets more than 0.6: up to 0.8 (1.8 times the pixels) held on fast phones while standing still, and lagged
## as soon as the level got busy. UI is always drawn at full sharpness.

const SCALES: Array[float] = [0.36, 0.44, 0.48, 0.52, 0.56, 0.6]
const SMALL_SHADOWS := 2       # so many of the first steps get a shadow map of 1024 px, not 2048: 3-4 ms on a Samsung M20
const GOAL_MS := 1000.0 / 60.0
const WINDOW := 0.75           # s of play per decision
const DEBT_LIMIT := 0.5        # 5 s at 18.7 ms, 3 s at 20 ms or 1.5 s at 22 ms and slower
const CALIBRATE_FRAMES := 10
const CALIBRATE_MAX_MS := 2500

static var wanted: bool = OS.has_feature("mobile")   # a check on the PC can switch it on
static var level: int = SCALES.size() - 1   # index in SCALES
static var _calibrated: bool = false

var is_playing: Callable             # () -> bool: only then are frames counted
var _picture: SubViewport
var _time := 0.0
var _gpu := 0.0                      # ms, sum of the window
var _frames := 0
var _debt := 0.0                     # lateness not yet made up for, in frames per frame
var _skip := 1.0                     # s to ignore: loading, a scale just changed

## Call it before the level is drawn for the first time: else the phone builds every shader for the window as well.
func setup(camera: Camera3D, hud_layer: CanvasLayer, playing: Callable) -> void:
	is_playing = playing
	_picture = SubViewport.new()
	_picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_picture.gui_disable_input = true
	_picture.positional_shadow_atlas_size = 0   # only the sun casts shadows
	add_child(_picture)
	RenderingServer.viewport_attach_camera(_picture.get_viewport_rid(), camera.get_camera_rid())
	var screen := TextureRect.new()
	screen.texture = _picture.get_texture()
	screen.material = preload("res://game/assets/materials/opaque_picture.tres")
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(screen)   # not a layer of its own: each one is another pass over the whole screen
	hud_layer.move_child(screen, 0)
	# Two costs that nobody sees on matte paint: the sky mirrored in it (drawn anew whenever the sun moves), and
	# smoother highlights.
	camera.get_world_3d().environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	RenderingServer.screen_space_roughness_limiter_set_active(false, 0.25, 0.18)
	get_window().disable_3d = true
	get_window().size_changed.connect(_apply)
	for view: Viewport in [get_window(), _picture]:
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	_apply()

func _exit_tree() -> void:
	get_window().disable_3d = false

## Once per session, behind the loading curtain with the widest view on screen: settles the sharpness before the
## player sees a frame, not during the opening flight. It climbs from the smallest picture for as long as 60 fps
## holds; a step is too slow only when it is late twice running (frames come later here than in play: Realme 6 Pro
## 17.5-23 ms, then a steady 16.7).
func calibrate() -> void:
	if _calibrated:
		return
	_calibrated = true
	var end := Time.get_ticks_msec() + CALIBRATE_MAX_MS
	var held := 0
	var late := 0
	level = 0
	while late < 2 and Time.get_ticks_msec() < end:
		_apply()
		var ms: float = await _measure()
		if ms > GOAL_MS * 1.05:
			late += 1
			continue
		late = 0
		held = level
		if level == SCALES.size() - 1:
			break
		level += 1
	level = held
	_apply()

## picture_ms() of a few frames at the setting just applied.
func _measure() -> float:
	for k in 3:   # the frames in which it takes hold
		await get_tree().process_frame
	var from := Time.get_ticks_usec()
	var gpu := 0.0
	for k in CALIBRATE_FRAMES:
		await get_tree().process_frame
		gpu += _gpu_ms()
	return picture_ms((Time.get_ticks_usec() - from) / 1000.0 / CALIBRATE_FRAMES, gpu / CALIBRATE_FRAMES)

func _process(delta: float) -> void:
	if not is_playing.is_valid() or not is_playing.call():
		_start_window()
		_skip = maxf(_skip, 0.5)
		return
	if _skip > 0.0:
		_skip -= delta
		return
	_time += delta
	_gpu += _gpu_ms()
	_frames += 1
	if _time < WINDOW:
		return
	var before := level
	decide(picture_ms(_time / _frames * 1000.0, _gpu / _frames))
	_start_window()
	if level != before:
		_skip = 0.4
		_apply()

func _start_window() -> void:
	_time = 0.0
	_gpu = 0.0
	_frames = 0

func _gpu_ms() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(_picture.get_viewport_rid()) \
		+ RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid())

## The frame time (ms) as far as the picture can be to blame for it: 0 if the graphics chip was idle for most of it.
## A chip that can't be measured reports 0; then every late frame counts.
static func picture_ms(ms: float, gpu_ms: float) -> float:
	return 0.0 if gpu_ms > 0.0 and gpu_ms < ms * 0.5 else ms

## One decision from the average picture_ms() of the last window. Separate from _process for the test.
func decide(ms: float) -> void:
	_debt = maxf(_debt + clampf(ms / GOAL_MS - 1.05, -0.05, 0.25), 0.0)
	if _debt < DEBT_LIMIT:
		return
	_debt = 0.0
	level = maxi(level - (2 if ms > GOAL_MS * 1.3 else 1), 0)

func _apply() -> void:
	_picture.size = Vector2i((Vector2(get_window().size) * SCALES[level]).round())
	# The same models and textures as at full size
	_picture.mesh_lod_threshold = get_window().mesh_lod_threshold * SCALES[level]
	_picture.texture_mipmap_bias = log(SCALES[level]) / log(2.0)
	RenderingServer.directional_shadow_atlas_set_size(1024 if level < SMALL_SHADOWS else 2048, true)
