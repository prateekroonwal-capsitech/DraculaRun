class_name RunCameraController
extends Camera3D

## RunCameraController — Angled follow camera for Shadow Run (portrait).
## Moved every rendered frame in _process from Dracula's interpolated position, so the
## node has physics interpolation OFF (CameraRig.tscn); with it on, it jitters at 90/120 Hz.
## Features:
##   1. Analytical screen-space follow: frames Dracula inside a guaranteed safe box.
##   2. Soft zone before hard clamp: raises follow speed smoothly as Dracula enters margin.
##   3. Safe box hard clamp: mathematical guarantee that Dracula never leaves screen in any direction.
##   4. Level bounds clamp with safe-box priority: respects level bounds unless Dracula would leave screen.
##   5. Two-finger pinch to zoom.
##   6. Planning view: smoothly pulls back and up while adjusting the sun.
##   7. Level intro: holds on the Goal, then one smooth drone flight up over the map and down onto Dracula.
##   8. Forward view: drops low and looks ahead when a house, a guard, a key, a gate or the crypt calls for it.
##   9. Occlusion fade: dynamically fades obstacles between camera and Dracula.

signal intro_finished

enum Mode {
	FOLLOW,
	PLANNING,
	INTRO,
	DEATH
}

@export_group("Framing & Safe Box")
## Camera height above the ground, meters.
@export var height: float = 7.6
## Distance behind the target along +Z, meters.
@export var distance: float = 5.2
## Downward pitch in degrees (30.0–50.0). Default 36.0: tilted up to see the village ahead.
@export_range(30.0, 50.0) var pitch_degrees: float = 36.0
## Default screen-space anchor X fraction of play view (0.50 = center).
@export_range(0.0, 1.0) var base_anchor_x: float = 0.50
## Default screen-space anchor Y fraction of play view (0.64 = lower-middle, more view ahead).
@export_range(0.0, 1.0) var base_anchor_y: float = 0.64
## Safe box horizontal margin fraction of play view (default 0.15 = 15%).
@export_range(0.05, 0.30) var safe_box_margin_h: float = 0.15
## Safe box vertical margin fraction of play view (default 0.15 = 15%).
@export_range(0.05, 0.30) var safe_box_margin_v: float = 0.15
## Soft margin inside safe box (~8% of play view) for smooth follow speed boost.
@export_range(0.02, 0.15) var soft_zone_margin: float = 0.08

@export_group("Follow")
## Spring frequency (rad/s): higher = tighter. A critically damped spring starts and stops smoothly;
## a running Dracula leads the camera by about 2 x speed / this (m).
@export var follow_frequency: float = 12.0
## Share of the play view (0..0.2) the camera leads along the level's camera path, ahead of Dracula.
@export_range(0.0, 0.2) var rail_lead_screen: float = 0.07
## How fast the lead, the tilt, the rise and the low/normal view follow the situation: the natural
## frequency (rad/s) of critically damped springs, so every change starts and stops smoothly
## (no snap) at any frame rate. About 4.7 / this = seconds to settle.
@export var situation_smoothing: float = 2.5
## The same for rising (over a roof, out of the low view): a little quicker, still smooth.
@export var situation_rise_smoothing: float = 4.0
## Over a roof the camera never planned for (lag at a street turn) it rises on this spring (rad/s);
## the hard floor below it is only a last resort, just above the roof itself.
@export var roof_spring: float = 9.0
## 1 = follow Dracula sideways fully; less pulls the camera toward the level's centre line.
@export_range(0.0, 1.0) var lateral_follow: float = 1.0

@export_group("Level Bounds")
## Clamp camera to level bounds (rect in XZ plane). Safe box always wins!
@export var enable_level_bounds: bool = true

@export_group("Pinch & Zoom")
## Minimum zoom distance.
@export var min_distance: float = 3.5
## Maximum zoom distance.
@export var max_distance: float = 12.0

@export_group("Planning View")
## Enable camera pull-back planning view while adjusting the sun (disabled by default).
@export var enable_planning_view: bool = false
## Extra distance behind Dracula when pulling back for sun adjustment.
@export var planning_extra_distance: float = 0.0
## Extra height when pulling back for sun adjustment.
@export var planning_extra_height: float = 0.0
## Extra pitch in degrees when pulling back for sun adjustment.
@export var planning_extra_pitch: float = 0.0
## Ease time in/out of planning view (seconds).
@export var planning_ease_time: float = 0.4

@export_group("Level Intro")
## Time the intro holds on the Goal (the target house) before the camera flies (seconds).
@export var intro_hold_time: float = 0.9
## Shortest pan from Goal to Dracula (seconds); longer levels pan for longer.
@export var intro_pan_time: float = 1.6
## Pan speed (m/s) used to stretch the pan on long levels, so it never swoops.
@export var intro_pan_speed: float = 12.0
## Longest pan (seconds).
@export var intro_pan_max_time: float = 3.2
## Time to blend from current intro pose to start pose when player taps to skip (seconds).
@export var intro_skip_blend_time: float = 0.3
## Opening flight, crypt to Dracula: seconds per unit of picture motion (one unit = the view panned by
## the camera's height, or zoomed 2.7x). Higher = calmer and longer.
@export var intro_flight_pace: float = 1.1
## Shortest and longest flight (s), after intro_hold_time on the crypt.
@export var intro_flight_min_time: float = 3.6
@export var intro_flight_max_time: float = 6.2
## Height kept above roofs on the way (m, on top of roof_clearance).
@export var intro_roof_height: float = 6.0
## Corners of the flight are rounded off over this long (s).
@export var intro_flight_smoothing: float = 0.5
## Pitch (deg) at the top of the flight.
@export_range(45.0, 80.0) var intro_overview_pitch: float = 62.0
## A tap during the intro plays the rest of it this many times faster (no cut).
@export var intro_skip_speed: float = 5.0

@export_group("Forward view")
## The low view, part way to third person: the street, the guards and the way ahead. The camera
## eases between it and the normal view by what it detects (see _forward_at): a house right behind
## Dracula, or something worth seeing ahead of him (set_watched: guards, keys, gates, the crypt).
@export var forward_height: float = 6.0
@export_range(20.0, 50.0) var forward_pitch: float = 31.0
@export_range(0.0, 1.0) var forward_anchor_y: float = 0.69
## Something this far ahead (m) calls for the low view fully (x) / not at all (y).
@export var watch_ahead: Vector2 = Vector2(10.0, 15.0)
## The same, sideways (m).
@export var watch_side: Vector2 = Vector2(5.0, 8.0)

@export_group("Buildings")
## Tilt (extra pitch, deg) limit for looking down past houses that would hide Dracula. Small: past
## it the camera goes low instead and the house fades.
@export var tilt_max: float = 6.0
## The camera stays at least this far (m) above any roof under it.
@export var roof_clearance: float = 1.5

@export_group("Death cam")
@export var death_height: float = 6.0
@export var death_distance: float = 6.5
@export var death_pitch_degrees: float = 30.0

@export_group("Occlusion Fade")
## Enable fading occluding objects between camera and Dracula.
@export var enable_occlusion_fade: bool = true
## Target transparency for occluding objects (0 = opaque, 1 = transparent).
@export_range(0.0, 1.0) var occluded_transparency: float = 0.8
## Buildings draw with the solid shader variants (no discard, so mobile GPUs keep early depth
## rejection) and switch to the *_fade twins only while they fade. Off = always the fade twins
## (the old behaviour), to compare on a phone.
@export var solid_buildings: bool = true
## Buildings at least this tall (m: gatehouses, towers) also fade when they hide the ground just
## ahead of Dracula (up the screen), so a gate he must pass through shows its passage early.
@export var tall_building_height: float = 10.0
## How far ahead of him (m along the level's route, or up the screen with no route) that check looks.
@export var ahead_clear_distance: Vector2 = Vector2(3.0, 6.0)
## Fade a building this long (s) before it would hide him: his position is also tested where his
## ground velocity takes him, so the fade is under way by the time he walks behind it.
@export var occlusion_anticipation: float = 0.3

@export_group("Debug")
@export var debug_logs: bool = false

# ── State ──────────────────────────────────────────────────────────────────
var _target: Node3D = null
var _mode: Mode = Mode.FOLLOW
const FIELD_CELL := 1.0
var _rail: PackedVector3Array = PackedVector3Array()   # camera path, a point every _rail_step m
var _rail_step: float = 0.5
var _rail_s: float = 0.0                 # Dracula's progress along the path (m)
var _field_origin: Vector2 = Vector2.ZERO
var _field_w: int = 0
var _field_h: int = 0
var _roof: PackedFloat32Array = PackedFloat32Array()   # lowest safe camera height per 1 m cell
var _tilt: PackedFloat32Array = PackedFloat32Array()   # extra pitch that sees him past the houses at this cell
var _near: PackedFloat32Array = PackedFloat32Array()   # 0..1 low view, where a house stands right behind this cell
var _watched: Array[Node3D] = []
var _max_roof: float = 0.0
var _extra_h: float = 0.0                # follow only, on top of _cur_height / _cur_pitch
var _extra_pitch: float = 0.0
var _lead: Vector2 = Vector2.ZERO        # screen px the anchor leads along the path
var _cam_vel: Vector2 = Vector2.ZERO     # spring velocity (x, z)

## Level centre line world X.
var center_x: float = 0.0
## Level bounding box in world XZ ground plane.
var level_bounds: Rect2 = Rect2()
## Optional reference to HUD for exact play view rect.
var hud: Node = null

# Current active parameters
var _base_distance: float = 5.2
var _base_height: float = 9.5
var _base_pitch: float = 45.0

var _cur_distance: float = 5.2
var _cur_height: float = 9.5
var _cur_pitch: float = 45.0

# Focus point on the ground (XZ)
var _focus_pos: Vector3 = Vector3.ZERO
var _cam_world_pos: Vector3 = Vector3.ZERO
var _cur_la_offset_x: float = 0.0
var _cur_la_offset_y: float = 0.0
var _prev_target_pos: Vector3 = Vector3.ZERO

# Debug metrics exposed for overlays / tests
var debug_screen_pos: Vector2 = Vector2.ZERO
var debug_screen_pct: Vector2 = Vector2.ZERO
var debug_soft_depth: float = 0.0
var debug_hard_clamp: bool = false
var debug_effective_speed: float = 0.0
var debug_safe_rect: Rect2 = Rect2()
var debug_soft_rect: Rect2 = Rect2()
var debug_target_anchor: Vector2 = Vector2.ZERO

# Tween tracking
var _planning_tween: Tween = null
var _intro_tween: Tween = null
var _is_planning_active: bool = false
var _intro_ended: bool = false
var _is_skipping_intro: bool = false
var _start_pose: Dictionary = {}
var _goal_pose: Dictionary = {}
var _save_mgr: SaveManager = null
var _level_id: String = ""

# Shake state
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_total: float = 0.0

# Occlusion fade: the props that can hide Dracula, their boxes and their own transparency
const OCCLUSION_FADE_RATE := 8.0   # 1/s
var _goal_target := Vector3.ZERO   # the goal point the intro opens on
# The planned opening flight: evenly timed samples, played by _fly()
var _flight_x := PackedFloat32Array()
var _flight_y := PackedFloat32Array()
var _flight_z := PackedFloat32Array()
var _flight_pitch := PackedFloat32Array()
var _flight_time := 0.0
var _flight_clock := 0.0   # below 0: still holding on the crypt
var _flight_rate := 1.0
var _flying := false
var _occl_prev_pos := Vector3.INF
var _lead_v := Vector2.ZERO
var _extra_pitch_v := 0.0
var _extra_h_v := 0.0
var _roof_add := 0.0
var _roof_prev := Vector3.INF
var _roof_add_v := 0.0
var _last_delta := 1.0 / 60.0
var _occl_vel := Vector3.ZERO
var _occluder_fade := PackedFloat32Array()   # current dither fade per occluder (shader buildings)
var _occluder_swapped: Array[bool] = []      # wearing the *_fade twins now
var _occluder_own: Array[Dictionary] = []    # surface -> its own override material while swapped
var _fade_twins := {}                        # ShaderMaterial (solid) -> its *_fade twin, or null
const SOLID_SHADERS := ["masonry", "plaster", "roof", "wood", "window_painted"]   # game/assets/shaders/<name>.gdshader
var _occluder_shaded: Array[bool] = []
var _occluders: Array[GeometryInstance3D] = []
var _occluder_boxes: Array[AABB] = []
var _occluder_base: PackedFloat32Array = PackedFloat32Array()

func _log(msg: String) -> void:
	if debug_logs or OS.is_debug_build():
		print("[CAM %dms] %s" % [Time.get_ticks_msec(), msg])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100 # Late update: runs after Dracula and scene updates
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = 40.0
	_base_distance = distance
	_base_height = height
	_base_pitch = pitch_degrees
	_cur_distance = distance
	_cur_height = height
	_cur_pitch = pitch_degrees
	set_process(true)
	set_physics_process(false)

func _exit_tree() -> void:
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
		_intro_tween = null
	if _planning_tween and _planning_tween.is_valid():
		_planning_tween.kill()
		_planning_tween = null

# ── Screen & Projection Math ───────────────────────────────────────────────

func get_play_view_rect() -> Rect2:
	if hud != null and is_instance_valid(hud) and hud.has_method("get_play_view_rect"):
		var r: Rect2 = hud.get_play_view_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			return r
	var vp := get_viewport()
	if vp:
		return vp.get_visible_rect()
	return Rect2(0.0, 0.0, 1080.0, 1920.0)

## Closed-form inverse camera placement: computes exact camera 3D position
## placing a world point on the ground (y=0) at screen pixel coordinate (target_sx, target_sy).
func camera_pos_for_screen_target(drac_pos: Vector3, target_sx: float, target_sy: float, cam_height: float, pitch_r: float) -> Vector3:
	var vp_rect := get_viewport().get_visible_rect()
	var vp_w := vp_rect.size.x
	var vp_h := vp_rect.size.y
	if vp_w <= 0.0 or vp_h <= 0.0:
		vp_w = 1080.0
		vp_h = 1920.0

	var aspect_ratio := vp_w / vp_h
	var hfov_rad := deg_to_rad(fov)
	var vfov_rad := 2.0 * atan(tan(hfov_rad * 0.5) / aspect_ratio)

	var tan_h := tan(hfov_rad * 0.5)
	var tan_v := tan(vfov_rad * 0.5)

	var cos_t := cos(pitch_r)
	var sin_t := sin(pitch_r)

	var ndc_x := (2.0 * target_sx - vp_w) / vp_w
	var ndc_y := (vp_h - 2.0 * target_sy) / vp_h

	var kx := ndc_x * tan_h
	var ky := ndc_y * tan_v

	var denom := sin_t - ky * cos_t
	if absf(denom) < 0.0001:
		denom = 0.0001

	var delta_z := -cam_height * (cos_t + ky * sin_t) / denom
	var z_depth := cam_height * sin_t - delta_z * cos_t

	var cam_x := drac_pos.x - kx * z_depth
	var cam_z := drac_pos.z - delta_z
	var cam_y := cam_height

	return Vector3(cam_x, cam_y, cam_z)

## Projects a 3D ground point to screen viewport pixels given camera position and pitch.
func project_to_screen(cam_pos: Vector3, point_3d: Vector3, pitch_r: float) -> Vector2:
	var vp_rect := get_viewport().get_visible_rect()
	var vp_w := vp_rect.size.x
	var vp_h := vp_rect.size.y
	if vp_w <= 0.0 or vp_h <= 0.0:
		vp_w = 1080.0
		vp_h = 1920.0

	var aspect_ratio := vp_w / vp_h
	var hfov_rad := deg_to_rad(fov)
	var vfov_rad := 2.0 * atan(tan(hfov_rad * 0.5) / aspect_ratio)

	var tan_h := tan(hfov_rad * 0.5)
	var tan_v := tan(vfov_rad * 0.5)

	var cos_t := cos(pitch_r)
	var sin_t := sin(pitch_r)

	var rel := point_3d - cam_pos
	var vx := rel.x
	var vy := rel.y * cos_t - rel.z * sin_t
	var vz := rel.y * sin_t + rel.z * cos_t
	var z_depth := -vz
	if z_depth <= 0.001:
		return Vector2(-9999.0, -9999.0)

	var ndc_x := (vx / z_depth) / tan_h
	var ndc_y := (vy / z_depth) / tan_v

	var sx := (ndc_x + 1.0) * 0.5 * vp_w
	var sy := (1.0 - ndc_y) * 0.5 * vp_h
	return Vector2(sx, sy)

# ── Level configuration ───────────────────────────────────────────────────

func apply_level_overrides(pitch: float, dist: float, h: float) -> void:
	if pitch > 0.0:
		pitch_degrees = pitch
	if dist > 0.0:
		distance = dist
	if h > 0.0:
		height = h
	_base_distance = distance
	_base_height = height
	_base_pitch = pitch_degrees
	_cur_distance = distance
	_cur_height = height
	_cur_pitch = pitch_degrees

# ── Gameplay Pose Calculation ──────────────────────────────────────────────

## Computes the exact camera pose that frames target_pos in gameplay mode
## (taking into account screen-space anchor, safe box, soft zone, lateral follow, and level bounds).
func get_gameplay_start_pose(target_pos: Vector3) -> Dictionary:
	var play_rect := get_play_view_rect()
	var S_min_x := play_rect.position.x + play_rect.size.x * safe_box_margin_h
	var S_max_x := play_rect.end.x - play_rect.size.x * safe_box_margin_h
	var S_min_y := play_rect.position.y + play_rect.size.y * safe_box_margin_v
	var S_max_y := play_rect.end.y - play_rect.size.y * safe_box_margin_v
	var fr := _framing(target_pos, _rail_nearest(target_pos), play_rect)
	var anchor: Vector2 = fr.anchor
	var pitch: float = _base_pitch + float(fr.extra_pitch)
	var h: float = _base_height + float(fr.extra_h)
	var pitch_r := deg_to_rad(pitch)
	var cam_pos := camera_pos_for_screen_target(target_pos, anchor.x, anchor.y, h, pitch_r)
	if lateral_follow < 0.99:
		var center_cam := camera_pos_for_screen_target(Vector3(center_x, 0.0, target_pos.z), anchor.x, anchor.y, h, pitch_r)
		cam_pos.x = lerpf(center_cam.x, cam_pos.x, lateral_follow)
	cam_pos = _clamp_bounds(cam_pos)
	# Safe box ALWAYS wins!
	var proj_screen := project_to_screen(cam_pos, target_pos, pitch_r)
	var clamped := Vector2(clampf(proj_screen.x, S_min_x, S_max_x), clampf(proj_screen.y, S_min_y, S_max_y))
	if clamped.distance_to(proj_screen) > 0.01:
		var req_cam := camera_pos_for_screen_target(target_pos, clamped.x, clamped.y, h, pitch_r)
		cam_pos.x = req_cam.x
		cam_pos.z = req_cam.z
	cam_pos.y = h
	return {
		"position": cam_pos, "rotation": Vector3(-pitch_r, 0.0, 0.0), "distance": _base_distance,
		"pitch": pitch, "height": h, "extra_pitch": fr.extra_pitch, "extra_h": fr.extra_h, "lead": fr.lead,
		"focus_pos": Vector3(cam_pos.x, 0.0, cam_pos.z - _base_distance), "anchor": anchor,
	}

func _clamp_bounds(p: Vector3) -> Vector3:
	if enable_level_bounds and level_bounds.size.x > 0.0 and level_bounds.size.y > 0.0:
		p.x = clampf(p.x, level_bounds.position.x, level_bounds.end.x)
		p.z = clampf(p.z, level_bounds.position.y + _cur_distance, level_bounds.end.y + _cur_distance)
	return p

func _apply_intro_step(pos: Vector3, pitch: float, dist: float, h: float) -> void:
	_cam_world_pos = pos
	_cur_pitch = pitch
	_cur_distance = dist
	_cur_height = h
	_focus_pos.x = pos.x
	_focus_pos.y = 0.0
	_focus_pos.z = pos.z - dist
	_apply()

# ── Follow API ────────────────────────────────────────────────────

func follow(target: Node3D) -> void:
	_target = target
	var tp: Vector3 = _get_target_pos()
	_prev_target_pos = tp
	_rail_s = _rail_nearest(tp)
	_snap_to_pose(get_gameplay_start_pose(tp))
	set_process(true)

## Put the follow camera exactly on a pose from get_gameplay_start_pose, at rest.
func _snap_to_pose(pose: Dictionary) -> void:
	_start_pose = pose
	_cur_pitch = _base_pitch
	_cur_height = _base_height
	_cur_distance = _base_distance
	_extra_pitch = pose.get("extra_pitch", 0.0)
	_extra_h = pose.get("extra_h", 0.0)
	_lead = pose.get("lead", Vector2.ZERO)
	_extra_pitch_v = 0.0
	_extra_h_v = 0.0
	_lead_v = Vector2.ZERO
	_cam_world_pos = pose.get("position", _cam_world_pos)
	_cam_vel = Vector2.ZERO
	_focus_pos = Vector3(_cam_world_pos.x, 0.0, _cam_world_pos.z - _cur_distance)
	_cur_la_offset_x = 0.0
	_cur_la_offset_y = 0.0
	_apply()

func stop_follow() -> void:
	_target = null
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
		_intro_tween = null
	_check_idle()

func _get_target_pos() -> Vector3:
	if _target == null:
		return Vector3.ZERO
	# Use physics-interpolated global transform origin for smooth 60/120Hz tracking
	return _target.get_global_transform_interpolated().origin

# ── Level Intro API ───────────────────────────────────────────────────────

func play_intro(goal_pos: Vector3, start_pos: Vector3, save_mgr: SaveManager = null, level_id: String = "") -> void:
	_save_mgr = save_mgr
	_level_id = level_id
	_intro_ended = false
	_is_skipping_intro = false
	_log("play_intro: goal=%s start=%s level_id=%s" % [str(goal_pos), str(start_pos), level_id])

	_mode = Mode.INTRO
	set_process(true)

	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()

	var actual_start_pos := start_pos
	if _target != null and is_instance_valid(_target):
		actual_start_pos = _get_target_pos()

	_rail_s = _rail_nearest(actual_start_pos)
	_start_pose = get_gameplay_start_pose(actual_start_pos)
	_goal_pose = get_gameplay_start_pose(goal_pos)
	_goal_target = goal_pos
	if level_bounds.size.x > 0.0 and level_bounds.size.y > 0.0:
		_play_overview_intro()
		return

	# Frame the Goal at the start of the intro
	var g_pos: Vector3 = _goal_pose.get("position", Vector3.ZERO)
	var g_pitch: float = _goal_pose.get("pitch", _cur_pitch)
	var g_dist: float = _goal_pose.get("distance", _cur_distance)
	var g_h: float = _goal_pose.get("height", _cur_height)
	_apply_intro_step(g_pos, g_pitch, g_dist, g_h)

	# Safety watchdog timer: guarantees intro will finish even if tweens fail or stall
	var pan_dur: float = _intro_pan_duration(goal_pos, actual_start_pos)
	var timeout: float = intro_hold_time + pan_dur + intro_skip_blend_time + 1.5
	get_tree().create_timer(timeout, false, false, true).timeout.connect(func() -> void:
		if _mode == Mode.INTRO and not _intro_ended:
			_log("intro safety watchdog timeout fired!")
			_end_intro()
	)

	var s_pos: Vector3 = _start_pose.get("position", Vector3.ZERO)
	var s_pitch: float = _start_pose.get("pitch", _cur_pitch)
	var s_dist: float = _start_pose.get("distance", _cur_distance)
	var s_h: float = _start_pose.get("height", _cur_height)

	_intro_tween = create_tween()
	_intro_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if intro_hold_time > 0.0:
		_intro_tween.tween_interval(intro_hold_time)

	_intro_tween.tween_method(
		func(t: float) -> void:
			var p: Vector3 = g_pos.lerp(s_pos, t)
			var pitch: float = lerpf(g_pitch, s_pitch, t)
			var dist: float = lerpf(g_dist, s_dist, t)
			var h: float = lerpf(g_h, s_h, t)
			_apply_intro_step(p, pitch, dist, h),
		0.0,
		1.0,
		pan_dur
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)   # sine: lowest peak speed of the in-out eases

	_intro_tween.finished.connect(_end_intro)

## Level intro, one continuous drone flight that never shows past the level: holds on the crypt
## (the target house) at the play angle, then flies over the middle of the map and down onto
## Dracula without stopping, landing at rest exactly on the play view. The ground track is a
## centripetal Catmull-Rom curve (no overshoot) flown by distance with a gentle take-off, a cruise
## and a longer, softer landing; the altitude and tilt rise and fall on one broad hump. Everything is
## planned here once; _fly() plays it.
func _play_overview_intro() -> void:
	var ov := _overview_track()
	var g: Vector3 = _goal_pose.position
	var e: Vector3 = _start_pose.position
	var top: Vector3 = ov.middle
	var g_h: float = _goal_pose.height
	var e_h: float = _start_pose.height
	var g_pitch: float = _goal_pose.pitch
	var e_pitch: float = _start_pose.pitch
	# The crypt shot is the gameplay framing at the goal; with a flat camera that looks past the
	# far edge, so tilt it down (same screen anchor) until its view of the ground fits the level.
	var fit := level_bounds.grow(0.2)
	while g_pitch < 75.0 and not fit.encloses(_view_on_ground(Vector3(g.x, g_h, g.z), deg_to_rad(g_pitch))):
		g_pitch += 1.0
		var a: Vector2 = _goal_pose.anchor
		g = _clamp_bounds(camera_pos_for_screen_target(_goal_target, a.x, a.y, g_h, deg_to_rad(g_pitch)))
	# Ground track (XZ): crypt view → over the middle of the map → Dracula's view; it always heads
	# the same way, so the drone never turns back. Altitude rides on top of it as one smooth hump.
	var pts: Array[Vector3] = [Vector3(g.x, 0.0, g.z), Vector3(top.x, 0.0, top.z), Vector3(e.x, 0.0, e.z)]
	var knots: Array[float] = [0.0]   # centripetal: knot spacing = sqrt(chord)
	for i in range(1, pts.size()):
		knots.append(knots[i - 1] + maxf(sqrt(pts[i].distance_to(pts[i - 1])), 0.01))
	const N := 240
	var arc := PackedFloat32Array([0.0])   # arc length, so the speed follows the profile, not the knots
	var prev := pts[0]
	for k in range(1, N + 1):
		var p := _spline_at(pts, knots, knots[-1] * k / N)
		arc.append(arc[k - 1] + p.distance_to(prev))
		prev = p
	var ground := arc[N]
	var xz_at := func(s: float) -> Vector3:
		var k := arc.bsearch(s)
		var j := clampi(k - 1, 0, N - 1)
		var f := clampf((s - arc[j]) / maxf(arc[j + 1] - arc[j], 0.0001), 0.0, 1.0)
		return _spline_at(pts, knots, knots[-1] * (j + f) / N)
	# Clamp the view, not the centre: at each point of the flight, the most of the hump (0..1) whose
	# view of the ground stays inside the level; the hump is scaled down to that, smoothly.
	const M := 120
	var room := PackedFloat32Array()
	room.resize(M + 1)
	var inner := level_bounds.grow(-0.5)
	for k in M + 1:
		var u := float(k) / M
		var hump := pow(sin(PI * u), 1.5)
		room[k] = 1.0
		if hump < 0.001:
			continue
		var p: Vector3 = xz_at.call(u * ground)
		var w := smoothstep(0.0, 1.0, u)
		var lo := 0.0
		var hi := 1.0
		for it in 14:
			var mid := (lo + hi) * 0.5
			var a := hump * mid
			var cam := Vector3(p.x, lerpf(lerpf(g_h, e_h, w), top.y, a), p.z)
			var view := _view_on_ground(cam, deg_to_rad(lerpf(lerpf(g_pitch, e_pitch, w), intro_overview_pitch, a)))
			if inner.encloses(view):
				lo = mid
			else:
				hi = mid
		room[k] = lo if lo < 0.999 else 1.0
	room = _smooth_below(room, 6)
	# Height, sampled along the ground track (u = 0..1): the hump, or the roofs under it, whichever is
	# higher (a smooth max: no corner where they meet), with one rise and one descent. The hump may be
	# lower than the level allows: the flight that moves the picture least wins (climbing high costs a
	# long zoom out and in, staying low a long pan).
	var hard := PackedFloat32Array()   # the roof floor of _apply(): never below it
	var roofs := PackedFloat32Array()
	for k in M + 1:
		var q: Vector3 = xz_at.call(float(k) / M * ground)
		roofs.append(_field(_roof, q.x, q.z))
		hard.append(roofs[k] - roof_clearance + 0.5)
	var ys := PackedFloat32Array()
	var ps := PackedFloat32Array()
	var least := INF
	for tenth in range(3, 11):
		var cy := PackedFloat32Array()
		var cp := PackedFloat32Array()
		var ends_y := PackedFloat32Array()
		for k in M + 1:
			var u := float(k) / M
			var w := smoothstep(0.0, 1.0, u)
			var hump := pow(sin(PI * u), 1.5) * room[k] * tenth * 0.1
			var by := lerpf(lerpf(g_h, e_h, w), top.y, hump)
			ends_y.append(by)
			var over := roofs[k] + (intro_roof_height if roofs[k] > 3.0 else 0.0)   # not skimming a roof: it would fill the screen
			cy.append(0.5 * (by + over + sqrt((by - over) * (by - over) + 9.0)))
			cp.append(lerpf(lerpf(g_pitch, e_pitch, w), intro_overview_pitch, hump))
		cy = _smooth_above(_unimodal(cy), 5)
		for k in M + 1:   # both ends on their own framing
			var u := float(k) / M
			cy[k] = maxf(lerpf(ends_y[k], cy[k], smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.94, 1.0, u))), hard[k] if k > 0 and k < M else 0.0)
		var cost := _picture_motion(cy, cp, ground / M)[-1]
		if cost < least:
			least = cost
			ys = cy
			ps = cp
	# Time: ease the motion of the picture (pan + zoom + tilt), not the metres flown. Easing the ground
	# distance alone let the camera fall from 50 m to 7 m within a few frames at the end.
	var travel := _picture_motion(ys, ps, ground / M)
	var dur := clampf(travel[-1] * intro_flight_pace, intro_flight_min_time, maxf(intro_flight_max_time, intro_flight_min_time))
	const K := 160
	_flight_x = PackedFloat32Array()
	_flight_y = PackedFloat32Array()
	_flight_z = PackedFloat32Array()
	_flight_pitch = PackedFloat32Array()
	for n in K + 1:
		var want := _flight_profile(float(n) / K) * travel[-1]
		var k := clampi(travel.bsearch(want) - 1, 0, M - 1)
		var f := clampf((want - travel[k]) / maxf(travel[k + 1] - travel[k], 0.00001), 0.0, 1.0)
		var q: Vector3 = xz_at.call((k + f) / M * ground)
		_flight_x.append(q.x)
		_flight_y.append(lerpf(ys[k], ys[k + 1], f))
		_flight_z.append(q.z)
		_flight_pitch.append(lerpf(ps[k], ps[k + 1], f))
	# Round off what is left of the corners over intro_flight_smoothing seconds, ends untouched.
	var rad := maxi(1, int(intro_flight_smoothing * 0.5 / dur * K))
	_flight_x = _blur(_flight_x, rad)
	_flight_y = _blur(_flight_y, rad)
	_flight_z = _blur(_flight_z, rad)
	_flight_pitch = _blur(_flight_pitch, rad)
	# Rounding may have cut into a roof or shown past the level: add the least height and tilt back,
	# itself smooth, and nothing at the two ends (their framing is safe already).
	var lift := PackedFloat32Array()
	for n in K + 1:
		lift.append(maxf(0.0, _field(_roof, _flight_x[n], _flight_z[n]) - roof_clearance + 0.6 - _flight_y[n]))
	lift = _smooth_above(lift, rad)
	for n in K + 1:
		_flight_y[n] += lift[n] * _free_of_ends(float(n) / K)
	var edge_fit := level_bounds.grow(0.2)
	# On a short level Dracula's own play view may reach a little past the edge: the landing grows into
	# that, instead of tilting down to hide it and dropping the tilt in the last frames.
	var home := edge_fit.merge(_view_on_ground(Vector3(_flight_x[K], _flight_y[K], _flight_z[K]), deg_to_rad(_flight_pitch[K])).grow(0.05))
	var tilt := PackedFloat32Array()
	for n in K + 1:
		var add := 0.0
		var near := smoothstep(0.3, 0.68, float(n) / K)
		var fit_now := Rect2(edge_fit.position.lerp(home.position, near), edge_fit.size.lerp(home.size, near))
		while _flight_pitch[n] + add < 80.0 and not fit_now.encloses(_view_on_ground(Vector3(_flight_x[n], _flight_y[n], _flight_z[n]), deg_to_rad(_flight_pitch[n] + add))):
			add += 0.5
		tilt.append(add)
	tilt = _smooth_above(tilt, rad)
	for n in K + 1:
		# Let go of gently over the landing: cut off late, it showed as a nod just before Dracula.
		_flight_pitch[n] += tilt[n] * smoothstep(0.0, 0.2, float(n) / K) * (1.0 - smoothstep(0.7, 1.0, float(n) / K))
	_flight_time = dur
	_flight_clock = -intro_hold_time
	_flight_rate = 1.0
	_flying = true
	_fly(0.0)

## The flight's own clock. A long frame (a loading hitch) holds the flight for a moment instead of
## jumping it ahead; a skip speeds it up smoothly.
func _fly(delta: float) -> void:
	if get_tree().paused:
		_apply()   # a story card is open: the flight waits for the player instead of running behind it
		return
	_flight_rate = lerpf(_flight_rate, maxf(intro_skip_speed, 1.0) if _is_skipping_intro else 1.0, 1.0 - exp(-8.0 * delta))
	if _is_skipping_intro and _flight_clock < 0.0:
		_flight_clock = 0.0
	_flight_clock += minf(delta, 1.0 / 30.0) * _flight_rate
	var t := clampf(_flight_clock / maxf(_flight_time, 0.01), 0.0, 1.0)
	_apply_intro_step(Vector3(_on_curve(_flight_x, t), 0.0, _on_curve(_flight_z, t)), _on_curve(_flight_pitch, t), _base_distance, _on_curve(_flight_y, t))
	if _flight_clock >= _flight_time:
		_flying = false
		_end_intro()

## How far the picture has moved at each sample, for the eye: panning and zooming as shares of the
## camera's height, tilting in radians. step = ground metres between samples.
static func _picture_motion(ys: PackedFloat32Array, ps: PackedFloat32Array, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for k in range(1, ys.size()):
		var pan := step / maxf(0.5 * (ys[k] + ys[k - 1]), 1.0)
		var zoom := log(maxf(ys[k], 1.0) / maxf(ys[k - 1], 1.0))
		var tilt := deg_to_rad(ps[k] - ps[k - 1])
		out.append(out[k - 1] + sqrt(pan * pan + zoom * zoom + tilt * tilt))
	return out

## 0 at both ends of the flight, 1 in between.
static func _free_of_ends(x: float) -> float:
	return smoothstep(0.0, 0.04, x) * (1.0 - smoothstep(0.96, 1.0, x))

## Three box blurs (close to a Gaussian). Past its ends the curve is mirrored, so it leaves and arrives
## at rest; the small shift that gives the two end values is taken out again, itself eased.
static func _blur(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var n := a.size()
	var out := a.duplicate()
	for pass_ in 3:
		var src := out.duplicate()
		for i in n:
			var acc := 0.0
			for d in range(-r, r + 1):
				var j := absi(i + d)
				acc += src[j if j < n else maxi(2 * (n - 1) - j, 0)]
			out[i] = acc / (2 * r + 1)
	var off0 := a[0] - out[0]
	var off1 := a[n - 1] - out[n - 1]
	for i in n:
		var x := float(i) / (n - 1)
		out[i] += off0 * (1.0 - smoothstep(0.0, 0.35, x)) + off1 * smoothstep(0.65, 1.0, x)
	return out

## Uniform cubic B-spline through the samples at t = 0..1: speed and acceleration are both
## continuous, so no sample shows as a kick. Starts and ends exactly on the first and last sample.
static func _on_curve(a: PackedFloat32Array, t: float) -> float:
	var n := a.size() - 1
	var x := t * n
	var i := mini(int(x), n - 1)
	var f := x - i
	var p0 := a[i - 1] if i > 0 else 2.0 * a[0] - a[1]
	var p3 := a[i + 2] if i + 2 <= n else 2.0 * a[n] - a[n - 1]
	var g := 1.0 - f
	return (g * g * g * p0 + (3.0 * f * f * f - 6.0 * f * f + 4.0) * a[i] + (3.0 * g * g * g - 6.0 * g * g + 4.0) * a[i + 1] + f * f * f * p3) / 6.0

## One rise and one descent: a running maximum from the start up to the peak and from the end
## back to it. Never lower than `a`.
static func _unimodal(a: PackedFloat32Array) -> PackedFloat32Array:
	var n := a.size()
	var peak := 0
	for i in n:
		if a[i] > a[peak]:
			peak = i
	var out := a.duplicate()
	for i in range(1, peak + 1):
		out[i] = maxf(out[i], out[i - 1])
	for i in range(n - 2, peak - 1, -1):
		out[i] = maxf(out[i], out[i + 1])
	return out

## A smooth curve that never falls below a (and stays one-rise-one-descent if a is).
static func _smooth_above(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var neg := PackedFloat32Array()
	for v in a:
		neg.append(-v)
	var sm := _smooth_below(neg, r)
	for i in sm.size():
		sm[i] = -sm[i]
	return sm

## A smooth curve that never rises above f: a min filter of radius r, then two box blurs of radius
## r (each blurred value averages minima whose windows all contain the point, so it stays below).
static func _smooth_below(f: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var n := f.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var m := f[i]
		for d in range(-2 * r, 2 * r + 1):
			m = minf(m, f[clampi(i + d, 0, n - 1)])
		out[i] = m
	for pass_ in 2:
		var src := out.duplicate()
		for i in n:
			var acc := 0.0
			for d in range(-r, r + 1):
				acc += src[clampi(i + d, 0, n - 1)]
			out[i] = acc / (2 * r + 1)
	return out

## Share of the path flown at x (0..1): speed rises over the first 28 % (smootherstep, so even the
## acceleration starts at 0), cruises, and falls over the last 40 % (a longer, softer landing).
static func _flight_profile(x: float) -> float:
	const A := 0.28
	const D := 0.40
	var area := 1.0 - 0.5 * (A + D)   # the integral of the speed shape over 0..1
	var xc := clampf(x, 0.0, 1.0)
	var s := 0.0
	if xc < A:
		s = A * _smootherstep_integral(xc / A)
	elif xc <= 1.0 - D:
		s = 0.5 * A + (xc - A)
	else:
		s = area - D * _smootherstep_integral((1.0 - xc) / D)
	return clampf(s / area, 0.0, 1.0)

## Integral of smootherstep (6u^5 - 15u^4 + 10u^3) from 0 to u.
static func _smootherstep_integral(u: float) -> float:
	return u * u * u * u * (u * (u - 3.0) + 2.5)

## Centripetal Catmull-Rom (Barry-Goldman) through pts at knot time t; the end segments use
## mirrored phantom points, so the curve starts and ends heading straight at its neighbour.
static func _spline_at(pts: Array[Vector3], knots: Array[float], t: float) -> Vector3:
	var i := _segment(knots, t)
	var p1 := pts[i]
	var p2 := pts[i + 1]
	var p0 := pts[i - 1] if i > 0 else p1 * 2.0 - p2
	var p3 := pts[i + 2] if i + 2 < pts.size() else p2 * 2.0 - p1
	var t1 := knots[i + 1] - knots[i]
	var t0 := knots[i] - knots[i - 1] if i > 0 else t1
	var t2 := knots[i + 2] - knots[i + 1] if i + 2 < pts.size() else t1
	return p1.cubic_interpolate_in_time(p2, p0, p3, clampf((t - knots[i]) / t1, 0.0, 1.0), t1, -t0, t1 + t2)

static func _segment(knots: Array[float], t: float) -> int:
	var i := 0
	while i < knots.size() - 2 and t > knots[i + 1]:
		i += 1
	return i

## The top of the flight: the highest camera (at intro_overview_pitch, centred on the level's width) whose
## view of the ground stays inside the level, kept above every roof; placed so the view touches the
## north end ("north") and the south end ("south"). On a level shorter than the view, both are the
## middle. view_len: the length of ground the view covers (m).
func _overview_track() -> Dictionary:
	var b := level_bounds.grow(-2.0) if minf(level_bounds.size.x, level_bounds.size.y) > 8.0 else level_bounds   # 2 m inset: the moves in and out of it stay inside too
	var pr := deg_to_rad(intro_overview_pitch)
	var c := b.get_center()
	var lo := 1.0
	var hi := far * 0.5
	for i in 24:
		var r := (lo + hi) * 0.5
		var fp := _view_on_ground(Vector3(c.x, r * sin(pr), c.y + r * cos(pr)), pr)
		if fp.size.x <= b.size.x and fp.size.y <= b.size.y:
			lo = r
		else:
			hi = r
	var r := maxf(lo, (_max_roof + 2.0) / sin(pr))
	var cam := Vector3(c.x, r * sin(pr), c.y + r * cos(pr))
	var fp := _view_on_ground(cam, pr)
	cam.x += c.x - fp.get_center().x
	var north := cam + Vector3(0.0, 0.0, b.position.y - fp.position.y)
	var south := cam + Vector3(0.0, 0.0, b.end.y - fp.end.y)
	var middle := cam + Vector3(0.0, 0.0, c.y - fp.get_center().y)
	if north.z > south.z:
		north = middle
		south = middle
	return {"north": north, "south": south, "middle": middle, "view_len": fp.size.y}

## The ground (XZ) the play view covers from cam at pitch_r: the box around where its four corners'
## rays meet y = 0. A corner ray that never meets the ground gives an endless box.
func _view_on_ground(cam: Vector3, pitch_r: float) -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1080.0, 1920.0)
	var tan_h := tan(deg_to_rad(fov) * 0.5)
	var tan_v := tan_h / (vp.x / vp.y)
	var play := get_play_view_rect()
	var box := Rect2()
	for k in 4:
		var sp := Vector2(play.position.x if k % 2 == 0 else play.end.x, play.position.y if k < 2 else play.end.y)
		var kx := (2.0 * sp.x - vp.x) / vp.x * tan_h
		var ky := (vp.y - 2.0 * sp.y) / vp.y * tan_v
		var d := Vector3(kx, ky * cos(pitch_r) - sin(pitch_r), -ky * sin(pitch_r) - cos(pitch_r))
		if d.y >= -0.001:
			return Rect2(-1e6, -1e6, 2e6, 2e6)
		var hit := cam + d * (cam.y / -d.y)
		var p := Vector2(hit.x, hit.z)
		box = Rect2(p, Vector2.ZERO) if k == 0 else box.expand(p)
	return box

func _intro_pan_duration(goal_pos: Vector3, start_pos: Vector3) -> float:
	var dist := Vector2(goal_pos.x - start_pos.x, goal_pos.z - start_pos.z).length()
	return clampf(dist / maxf(intro_pan_speed, 0.1), maxf(intro_pan_time, 0.05), maxf(intro_pan_max_time, intro_pan_time))

## `instant` (Retry): cut straight to the start pose instead of blending from the goal.
func skip_intro(instant: bool = false) -> void:
	if _mode != Mode.INTRO or _intro_ended or _is_skipping_intro:
		return
	_log("skip_intro (instant=%s)" % str(instant))
	_is_skipping_intro = true
	if _flying and not instant:
		return   # _fly() hurries through the rest of the path: no cut
	if instant or _intro_tween == null or not _intro_tween.is_valid():
		_end_intro()
		return
	_intro_tween.set_speed_scale(maxf(intro_skip_speed, 1.0))   # the rest of the path, fast: no cut

func _end_intro() -> void:
	if _intro_ended or _mode != Mode.INTRO:
		return
	_intro_ended = true
	_is_skipping_intro = false
	_flying = false
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
		_intro_tween = null
	_mode = Mode.FOLLOW
	if _target:
		var tp := _get_target_pos()
		_prev_target_pos = tp
		_rail_s = _rail_nearest(tp)
		if _start_pose.is_empty():
			_start_pose = get_gameplay_start_pose(tp)
	if not _start_pose.is_empty():
		_snap_to_pose(_start_pose)   # the intro's last frame, now at rest under the follow camera
	_log("intro finished -> Mode.FOLLOW at %s" % str(_cam_world_pos))
	intro_finished.emit()

func is_intro_playing() -> bool:
	return _mode == Mode.INTRO and not _intro_ended

# ── Planning View API ─────────────────────────────────────────────────────

func set_planning_active(active: bool) -> void:
	if not enable_planning_view:
		_is_planning_active = false
		return
	if _mode == Mode.DEATH or _mode == Mode.INTRO:
		return
	_is_planning_active = active

	if _planning_tween and _planning_tween.is_valid():
		_planning_tween.kill()

	_planning_tween = create_tween().set_parallel(true)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)

	var target_dist := _base_distance + (planning_extra_distance if active else 0.0)
	var target_h := _base_height + (planning_extra_height if active else 0.0)
	var target_pitch := _base_pitch + (planning_extra_pitch if active else 0.0)

	_planning_tween.tween_property(self, "_cur_distance", target_dist, planning_ease_time)
	_planning_tween.tween_property(self, "_cur_height", target_h, planning_ease_time)
	_planning_tween.tween_property(self, "_cur_pitch", target_pitch, planning_ease_time)

	set_process(true)

# ── Pinch & Zoom API ───────────────────────────────────────────────────────

func zoom_delta(delta: float) -> void:
	if _mode == Mode.DEATH or _mode == Mode.INTRO:
		return
	_base_distance = clampf(_base_distance + delta, min_distance, max_distance)
	_cur_distance = clampf(_cur_distance + delta, min_distance, max_distance)
	_apply()
	set_process(true)

func zoom_by(factor: float) -> void:
	if _mode == Mode.DEATH or _mode == Mode.INTRO or absf(factor - 1.0) < 0.001:
		return
	var new_dist := clampf(_base_distance * factor, min_distance, max_distance)
	var diff := new_dist - _base_distance
	zoom_delta(diff)

func notify_dracula_moving() -> void:
	pass

# ── Death cam & Shake ─────────────────────────────────────────────────────

func focus_death(duration: float = 1.5) -> void:
	_cur_height += _extra_h      # keep the follow view's tilt / rise as the death cam's start
	_cur_pitch += _extra_pitch
	_extra_h = 0.0
	_extra_pitch = 0.0
	_extra_h_v = 0.0
	_extra_pitch_v = 0.0
	_mode = Mode.DEATH
	var tw := create_tween().set_parallel(true)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_cur_height", death_height, duration)
	tw.tween_property(self, "_cur_distance", death_distance, duration)
	tw.tween_property(self, "_cur_pitch", death_pitch_degrees, duration)
	set_process(true)

func shake(strength: float, duration: float) -> void:
	_shake_strength = strength
	_shake_time = duration
	_shake_total = duration
	set_process(true)

# ── Process & Follow Updates ──────────────────────────────────────────────

func _process(delta: float) -> void:
	_last_delta = delta
	match _mode:
		Mode.FOLLOW:
			if _target:
				_update_follow(delta)

		Mode.INTRO:
			if _flying:
				_fly(delta)
			else:
				_apply()

		Mode.DEATH:
			_apply()

	# Shake decay
	if _shake_time > 0.0:
		# trauma-style: summed sines (never a random buzz), fading with the square of time left
		var k := _shake_time / maxf(_shake_total, 0.001)
		var amp := _shake_strength * k * k
		var t := Time.get_ticks_msec() * 0.001
		h_offset = amp * sin(t * 47.0)
		v_offset = amp * sin(t * 61.0 + 1.3)
		_shake_time -= delta
	else:
		_shake_time = 0.0
		h_offset = 0.0
		v_offset = 0.0

	# Occlusion fade check
	if enable_occlusion_fade and _target and _mode == Mode.FOLLOW:
		_update_occlusion_fade(delta)

	_check_idle()

func _update_follow(delta: float) -> void:
	var tp := _get_target_pos()
	_prev_target_pos = tp
	var play_rect := get_play_view_rect()
	var S_min_x := play_rect.position.x + play_rect.size.x * safe_box_margin_h
	var S_max_x := play_rect.end.x - play_rect.size.x * safe_box_margin_h
	var S_min_y := play_rect.position.y + play_rect.size.y * safe_box_margin_v
	var S_max_y := play_rect.end.y - play_rect.size.y * safe_box_margin_v
	var soft := _soft_rect(play_rect)
	debug_safe_rect = Rect2(S_min_x, S_min_y, S_max_x - S_min_x, S_max_y - S_min_y)
	debug_soft_rect = soft

	# 1. The situation at his spot (smoothed): lead along the camera path, tilt over houses that
	#    would hide him, rise over roofs. Nothing here toggles: all of it comes from smooth maps.
	if _rail.size() >= 2:
		_rail_s = _rail_project(tp, _rail_s)
	var fr := _framing(tp, _rail_s, play_rect)
	var r_lead := _spring2(_lead, _lead_v, fr.lead, situation_smoothing, delta)
	_lead = r_lead[0]
	_lead_v = r_lead[1]
	var up: float = fr.extra_h
	var w_h := situation_rise_smoothing if up > _extra_h else situation_smoothing
	var r_p := _spring1(_extra_pitch, _extra_pitch_v, fr.extra_pitch, w_h, delta)
	_extra_pitch = r_p.x
	_extra_pitch_v = r_p.y
	var r_h := _spring1(_extra_h, _extra_h_v, up, w_h, delta)
	_extra_h = r_h.x
	_extra_h_v = r_h.y
	var cam_h := _cur_height + _extra_h
	var pitch_r := deg_to_rad(_cur_pitch + _extra_pitch)
	var ax := clampf(play_rect.position.x + play_rect.size.x * base_anchor_x + _lead.x, soft.position.x, soft.end.x)
	var ay := clampf(play_rect.position.y + play_rect.size.y * base_anchor_y + _lead.y, soft.position.y, soft.end.y)
	debug_target_anchor = Vector2(ax, ay)

	# 2. Where the camera wants to be, kept inside the level.
	var ideal := camera_pos_for_screen_target(tp, ax, ay, cam_h, pitch_r)
	if lateral_follow < 0.99:
		var center_cam := camera_pos_for_screen_target(Vector3(center_x, 0.0, tp.z), ax, ay, cam_h, pitch_r)
		ideal.x = lerpf(center_cam.x, ideal.x, lateral_follow)
	ideal = _clamp_bounds(ideal)
	var ideal_screen := project_to_screen(ideal, tp, pitch_r)   # the target itself keeps him in the safe box
	var ideal_clamped := Vector2(clampf(ideal_screen.x, S_min_x, S_max_x), clampf(ideal_screen.y, S_min_y, S_max_y))
	if ideal_clamped.distance_to(ideal_screen) > 0.01:
		var req := camera_pos_for_screen_target(tp, ideal_clamped.x, ideal_clamped.y, cam_h, pitch_r)
		ideal.x = req.x
		ideal.z = req.z

	# 3. Critically damped spring: starts and stops smoothly at any frame rate, never overshoots.
	#    Stiffer while he is in the soft zone near the screen edge.
	var cur_screen := project_to_screen(Vector3(_cam_world_pos.x, cam_h, _cam_world_pos.z), tp, pitch_r)
	var depth := 0.0
	if cur_screen.x < soft.position.x:
		depth = (soft.position.x - cur_screen.x) / maxf(play_rect.size.x * soft_zone_margin, 1.0)
	elif cur_screen.x > soft.end.x:
		depth = (cur_screen.x - soft.end.x) / maxf(play_rect.size.x * soft_zone_margin, 1.0)
	if cur_screen.y < soft.position.y:
		depth = maxf(depth, (soft.position.y - cur_screen.y) / maxf(play_rect.size.y * soft_zone_margin, 1.0))
	elif cur_screen.y > soft.end.y:
		depth = maxf(depth, (cur_screen.y - soft.end.y) / maxf(play_rect.size.y * soft_zone_margin, 1.0))
	depth = clampf(depth, 0.0, 1.0)
	debug_soft_depth = depth
	var omega := follow_frequency * (1.0 + 2.0 * depth * depth)
	debug_effective_speed = omega
	var goal := Vector2(ideal.x, ideal.z)
	var change := Vector2(_cam_world_pos.x, _cam_world_pos.z) - goal
	var temp := (_cam_vel + change * omega) * delta
	var e := exp(-omega * delta)
	_cam_vel = (_cam_vel - temp * omega) * e
	var cur := goal + (change + temp) * e
	_cam_world_pos = Vector3(cur.x, cam_h, cur.y)

	# 4. Hard clamp: Dracula never leaves the safe box (rare: the spring keeps him well inside).
	var proj_screen := project_to_screen(_cam_world_pos, tp, pitch_r)
	var clamped := Vector2(clampf(proj_screen.x, S_min_x, S_max_x), clampf(proj_screen.y, S_min_y, S_max_y))
	debug_hard_clamp = clamped.distance_to(proj_screen) > 0.01
	if debug_hard_clamp:
		var req_cam := camera_pos_for_screen_target(tp, clamped.x, clamped.y, cam_h, pitch_r)
		_cam_world_pos.x = req_cam.x
		_cam_world_pos.z = req_cam.z
		proj_screen = clamped
	debug_screen_pos = proj_screen
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0:
		debug_screen_pct = Vector2(proj_screen.x / vp_size.x, proj_screen.y / vp_size.y) * 100.0
	_focus_pos.x = _cam_world_pos.x
	_focus_pos.z = _cam_world_pos.z - _cur_distance
	_apply()

func _soft_rect(play_rect: Rect2) -> Rect2:
	var mx := play_rect.size.x * (safe_box_margin_h + soft_zone_margin)
	var my := play_rect.size.y * (safe_box_margin_v + soft_zone_margin)
	return Rect2(play_rect.position.x + mx, play_rect.position.y + my, play_rect.size.x - 2.0 * mx, play_rect.size.y - 2.0 * my)

## Critically damped spring, exact step (frame-rate independent): returns Vector2(value, velocity).
static func _spring1(x: float, v: float, target: float, w: float, dt: float) -> Vector2:
	var e := exp(-w * dt)
	var d := x - target
	var t := (v + w * d) * dt
	return Vector2(target + (d + t) * e, (v - w * t) * e)

static func _spring2(x: Vector2, v: Vector2, target: Vector2, w: float, dt: float) -> Array:
	var e := exp(-w * dt)
	var d := x - target
	var t := (v + w * d) * dt
	return [target + (d + t) * e, (v - w * t) * e]

func _apply() -> void:
	var follow := _mode == Mode.FOLLOW
	global_position = Vector3(_focus_pos.x, _focus_pos.y + _cur_height + (_extra_h if follow else 0.0), _focus_pos.z + _cur_distance)
	# Hard rule, like a spring arm: never inside a house. The target pose already keeps above the
	# roofs, but the smoothed tilt, the spring and the bounds clamp can carry the camera over a
	# roof it did not plan for (the low forward view at a street turn). _roof is blurred into
	# slopes, so this glides up and over instead of snapping.
	var floor_y := _field(_roof, global_position.x, global_position.z)
	# Look ahead along the camera's own motion (0.5 s) so it starts climbing before the roof.
	var cam_v := (global_position - _roof_prev) / maxf(_last_delta, 0.001) if _roof_prev != Vector3.INF else Vector3.ZERO
	_roof_prev = global_position
	var ahead_y := _field(_roof, global_position.x + cam_v.x * 0.5, global_position.z + cam_v.z * 0.5) if cam_v.length() < 30.0 else floor_y
	var r_roof := _spring1(_roof_add, _roof_add_v, maxf(0.0, maxf(floor_y, ahead_y) - global_position.y) if follow else 0.0, roof_spring, _last_delta)   # the intro plans its own roofs
	_roof_add = r_roof.x
	_roof_add_v = r_roof.y
	var pitch := deg_to_rad(_cur_pitch + (_extra_pitch if follow else 0.0))
	# Climb back along the view line, not straight up: what is on screen stays where it is.
	# (Follow only: the intro flies over open map where straight up is the safe way.)
	global_position += Vector3(0.0, 1.0, cos(pitch) / maxf(sin(pitch), 0.3) if follow else 0.0) * _roof_add
	global_position.y = maxf(global_position.y, maxf(floor_y, _field(_roof, global_position.x, global_position.z)) - roof_clearance + 0.5)
	global_rotation = Vector3(-pitch, 0.0, 0.0)

## Level data for the path camera: its path (ShadowLevel.camera_rail) and the buildings
## (ShadowLevel.building_boxes) it must keep above and see past. Builds small 1 m maps once:
## the lowest safe camera height, and for every spot Dracula can stand on how low the camera must
## come in, or else the small tilt, that sees his chest past every house. Where nothing does, it
## comes in low and the house in the way fades.
func set_level_layout(rail: PackedVector3Array, boxes: Array[AABB], bounds: Rect2) -> void:
	_rail = rail
	_rail_step = maxf(rail[0].distance_to(rail[1]), 0.05) if rail.size() >= 2 else 0.5
	_rail_s = 0.0
	var area := bounds.grow(14.0)   # the camera sits up to ~10 m south of what it frames
	_field_origin = area.position
	_field_w = int(ceil(area.size.x / FIELD_CELL)) + 1
	_field_h = int(ceil(area.size.y / FIELD_CELL)) + 1
	_roof = PackedFloat32Array()
	_roof.resize(_field_w * _field_h)
	_tilt = PackedFloat32Array()
	_tilt.resize(_field_w * _field_h)
	_near = PackedFloat32Array()
	_near.resize(_field_w * _field_h)
	_max_roof = 0.0
	var solid: Array[AABB] = []
	for b in boxes:
		_max_roof = maxf(_max_roof, b.end.y)
		_stamp_max(_roof, Rect2(b.position.x - 1.0, b.position.z - 1.0, b.size.x + 2.0, b.size.z + 2.0), b.end.y + roof_clearance)
		if minf(b.size.x, b.size.z) >= 0.8:   # posts and lamps hide nothing
			solid.append(b.grow(0.15))
	_roof = _filter(_roof, 2, true)     # widen the roof map first so the blur never lowers a roof
	for n in 2:
		_roof = _filter(_roof, 1, false)
	var play := get_play_view_rect()
	var ax := play.position.x + play.size.x * base_anchor_x
	var ay := play.position.y + play.size.y * base_anchor_y
	for gz in _field_h:
		var z := _field_origin.y + (gz + 0.5) * FIELD_CELL
		if z < bounds.position.y or z > bounds.end.y:
			continue
		var row: Array[AABB] = []   # houses that can stand between him and a camera south of him
		for b in solid:
			if b.end.z > z - 0.5 and b.position.z < z + 18.0:
				row.append(b)
		for gx in _field_w:
			var x := _field_origin.x + (gx + 0.5) * FIELD_CELL
			if x < bounds.position.x or x > bounds.end.x:
				continue
			var chest := Vector3(x, 0.8, z)
			var free := true
			for b in row:
				if b.has_point(chest):
					free = false
					break
			if not free:
				continue   # inside a house: he never stands here
			var i := gz * _field_w + gx
			var found := false
			for w: float in [0.0, 0.5, 1.0]:
				var h := lerpf(_base_height, forward_height, w)
				var y := play.position.y + play.size.y * lerpf(base_anchor_y, forward_anchor_y, w)
				var cam := camera_pos_for_screen_target(Vector3(x, 0.0, z), ax, y, h, deg_to_rad(lerpf(_base_pitch, forward_pitch, w)))
				if _field(_roof, cam.x, cam.z) <= h and _sees(row, cam, chest):
					_near[i] = w
					found = true
					break
			var ep := 2.0
			while not found and ep <= tilt_max + 0.01:
				var cam := camera_pos_for_screen_target(Vector3(x, 0.0, z), ax, ay, _base_height, deg_to_rad(_base_pitch + ep))
				if _field(_roof, cam.x, cam.z) <= _base_height and _sees(row, cam, chest):
					_tilt[i] = ep
					found = true
				ep += 2.0
			if not found:
				_near[i] = 1.0
	_tilt = _filter(_tilt, 3, true)     # widen first (3 m: the camera eases in, so it must start early)
	_near = _filter(_near, 3, true)
	for n in 2:
		_tilt = _filter(_tilt, 1, false)
		_near = _filter(_near, 1, false)

## True when the segment camera → his chest misses every house (the last 0.6 m is his own space).
static func _sees(houses: Array[AABB], cam: Vector3, chest: Vector3) -> bool:
	var end := chest + (cam - chest).normalized() * 0.6
	for b in houses:
		if b.intersects_segment(cam, end):
			return false
	return true

func _cell_x(x: float) -> int:
	return clampi(int(floor((x - _field_origin.x) / FIELD_CELL)), 0, _field_w - 1)

func _cell_z(z: float) -> int:
	return clampi(int(floor((z - _field_origin.y) / FIELD_CELL)), 0, _field_h - 1)

func _stamp_max(f: PackedFloat32Array, r: Rect2, v: float) -> void:
	for gz in range(_cell_z(r.position.y), _cell_z(r.end.y) + 1):
		for gx in range(_cell_x(r.position.x), _cell_x(r.end.x) + 1):
			var i := gz * _field_w + gx
			f[i] = maxf(f[i], v)

## Separable (2r+1)^2 filter: max (dilate) or mean (blur).
func _filter(f: PackedFloat32Array, r: int, use_max: bool) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(f.size())
	var out := PackedFloat32Array()
	out.resize(f.size())
	for pass_ in 2:
		var src := f if pass_ == 0 else tmp
		var dst := tmp if pass_ == 0 else out
		for gz in _field_h:
			for gx in _field_w:
				var acc := 0.0
				var cnt := 0
				for d in range(-r, r + 1):
					var x := gx + (d if pass_ == 0 else 0)
					var z := gz + (d if pass_ == 1 else 0)
					if x < 0 or z < 0 or x >= _field_w or z >= _field_h:
						continue
					var v := src[z * _field_w + x]
					acc = maxf(acc, v) if use_max else acc + v
					cnt += 1
				dst[gz * _field_w + gx] = acc if use_max else acc / maxf(cnt, 1)
	return out

func _field(f: PackedFloat32Array, x: float, z: float) -> float:
	if f.is_empty() or _field_w < 2 or _field_h < 2:
		return 0.0
	var fx := (x - _field_origin.x) / FIELD_CELL - 0.5
	var fz := (z - _field_origin.y) / FIELD_CELL - 0.5
	var ix := clampi(int(floor(fx)), 0, _field_w - 2)
	var iz := clampi(int(floor(fz)), 0, _field_h - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var i := iz * _field_w + ix
	return lerpf(lerpf(f[i], f[i + 1], tx), lerpf(f[i + _field_w], f[i + _field_w + 1], tx), tz)

## What the camera looks out for ahead of Dracula: guards, keys, gates, the crypt.
func set_watched(nodes: Array[Node3D]) -> void:
	_watched = nodes

## How much of the low view fits Dracula at `tp`, 0..1. Everything fades in and out with distance,
## so the camera never snaps.
func _forward_at(tp: Vector3) -> float:
	var w := _field(_near, tp.x, tp.z)
	for n in _watched:
		w = maxf(w, _interest(n, tp))
	return w

## How much a watched thing matters from `tp`, 0..1: near and ahead, and not already dealt with.
func _interest(n: Node3D, tp: Vector3) -> float:
	if not is_instance_valid(n) or not n.is_visible_in_tree() or (n is VillagerController and n.is_down) 			or (n is CryptKey and n.is_collected) or (n is SunGate and n.is_open):
		return 0.0
	var d := n.global_position - tp
	return smoothstep(0.0, 2.0, -d.z) * (1.0 - smoothstep(watch_ahead.x, watch_ahead.y, -d.z)) * (1.0 - smoothstep(watch_side.x, watch_side.y, absf(d.x)))

## Play-view targets for Dracula at `tp` (path progress `s`): screen lead along the camera path
## (fading out when he is far from it), the low view (_forward_at), tilt over houses south of him,
## and the rise that keeps the camera above the roofs under it.
func _framing(tp: Vector3, s: float, play_rect: Rect2) -> Dictionary:
	var lead := Vector2.ZERO
	if _rail.size() >= 2:
		var on := _rail_at(s)
		var near := 1.0 - smoothstep(3.0, 7.0, Vector2(on.x - tp.x, on.z - tp.z).length())
		var dir := _rail_dir(s)
		lead = Vector2(-dir.x * play_rect.size.x, -dir.z * play_rect.size.y) * rail_lead_screen * near
	var fwd := _forward_at(tp)
	lead.y += (forward_anchor_y - base_anchor_y) * play_rect.size.y * fwd
	var soft := _soft_rect(play_rect)
	var ax := clampf(play_rect.position.x + play_rect.size.x * base_anchor_x + lead.x, soft.position.x, soft.end.x)
	var ay := clampf(play_rect.position.y + play_rect.size.y * base_anchor_y + lead.y, soft.position.y, soft.end.y)
	var extra_pitch := (forward_pitch - _base_pitch) * fwd + _field(_tilt, tp.x, tp.z) * (1.0 - fwd)
	var pitch_r := deg_to_rad(_base_pitch + extra_pitch)
	var h0 := lerpf(_base_height, forward_height, fwd)
	var cam := camera_pos_for_screen_target(tp, ax, ay, h0, pitch_r)
	var need := maxf(h0, _field(_roof, cam.x, cam.z))
	if _mode == Mode.FOLLOW:   # also where the (lagging) camera is now, so it rises in time, gently
		need = maxf(need, _field(_roof, global_position.x, global_position.z))
	if need > h0:   # the camera's spot moves as it rises: check once more there
		cam = camera_pos_for_screen_target(tp, ax, ay, need, pitch_r)
		need = maxf(need, _field(_roof, cam.x, cam.z))
	return {"lead": lead, "anchor": Vector2(ax, ay), "extra_pitch": extra_pitch, "extra_h": need - _base_height}

func _rail_length() -> float:
	return maxf(_rail.size() - 1, 0) * _rail_step

func _rail_at(s: float) -> Vector3:
	var n := _rail.size()
	if n == 0:
		return Vector3.ZERO
	if n == 1:
		return _rail[0]
	var f := clampf(s / _rail_step, 0.0, n - 1.0)
	var i := mini(int(f), n - 2)
	return _rail[i].lerp(_rail[i + 1], f - i)

func _rail_dir(s: float) -> Vector3:
	var d := _rail_at(s + 2.0) - _rail_at(s - 2.0)
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

func _rail_nearest(p: Vector3) -> float:
	var best := 0.0
	var best_d := INF
	for i in _rail.size():
		var d := Vector2(_rail[i].x - p.x, _rail[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i * _rail_step
	return best

## Dracula's progress: the nearest path point near the last one (a parallel lane never makes it
## jump); far from the path it searches the whole path.
func _rail_project(p: Vector3, hint: float) -> float:
	var n := _rail.size()
	var best := hint
	var best_d := INF
	for i in range(clampi(int((hint - 8.0) / _rail_step), 0, n - 1), clampi(int((hint + 8.0) / _rail_step), 0, n - 1) + 1):
		var d := Vector2(_rail[i].x - p.x, _rail[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i * _rail_step
	return best if best_d < 36.0 else _rail_nearest(p)

## Called once per level with the props that can hide Dracula (ShadowLevel.building_meshes).
func set_occluders(meshes: Array[GeometryInstance3D]) -> void:
	_occluders = meshes.duplicate()
	_occluder_boxes.clear()
	_occluder_base = PackedFloat32Array()
	_occluder_fade = PackedFloat32Array()
	_occluder_shaded.clear()
	_occluder_swapped.clear()
	_occluder_own.clear()
	for m in _occluders:
		_occluder_boxes.append(m.global_transform * m.get_aabb())
		_occluder_base.append(m.transparency)
		_occluder_fade.append(0.0)
		# Building shaders (surface_common) fade by dither through `occl_fade`; the per-instance
		# `transparency` never shows on a shader that doesn't write ALPHA.
		var mi := m as MeshInstance3D
		var mat: Material = mi.get_active_material(0) if mi and mi.mesh and mi.mesh.get_surface_count() > 0 else null
		_occluder_shaded.append(mat is ShaderMaterial)
		_occluder_swapped.append(false)
		_occluder_own.append({})
	# Compile the four fade shaders now (behind the loading curtain), not on the first fade.
	for i in _occluders.size():
		_set_fade_twins(i, true)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if solid_buildings:
		for i in _occluders.size():
			_set_fade_twins(i, false)

## Puts occluder i in its *_fade twin materials (on) or back in its own (off).
func _set_fade_twins(i: int, on: bool) -> void:
	var mi := _occluders[i] as MeshInstance3D
	if mi == null or not is_instance_valid(mi) or mi.mesh == null or _occluder_swapped[i] == on:
		return
	_occluder_swapped[i] = on
	var own := _occluder_own[i]
	if not on:
		for s: int in own:
			mi.set_surface_override_material(s, own[s])   # often null: the mesh's own material again
		own.clear()
		return
	for s in mi.mesh.get_surface_count():
		var twin := _fade_twin(mi.get_active_material(s))
		if twin:
			own[s] = mi.get_surface_override_material(s)
			mi.set_surface_override_material(s, twin)

## The same material on the *_fade variant of its building shader (cached), or null.
func _fade_twin(mat: Material) -> ShaderMaterial:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return null
	if not _fade_twins.has(sm):
		var twin: ShaderMaterial = null
		var path := sm.shader.resource_path
		for name: String in SOLID_SHADERS:
			if path == "res://game/assets/shaders/%s.gdshader" % name:
				twin = sm.duplicate() as ShaderMaterial
				twin.shader = load("res://game/assets/shaders/%s_fade.gdshader" % name)
		_fade_twins[sm] = twin
	return _fade_twins[sm]

## Fades every prop that stands between the camera and Dracula's chest, and fades it back once he
## is clear. Used where no camera angle can see him (under an arch, right behind a tall house).
func _update_occlusion_fade(delta: float) -> void:
	var from := global_position
	var base := _get_target_pos()
	# Him (chest and head), then for tall buildings the ground just ahead of him.
	var him: Array[Vector3] = [base + Vector3(0.0, 0.8, 0.0), base + Vector3(0.0, 1.7, 0.0)]
	# His velocity, measured here (smoothed) so it works for any followed node.
	if delta > 0.0:
		var raw_v := (base - _occl_prev_pos) / delta if _occl_prev_pos != Vector3.INF else Vector3.ZERO
		if raw_v.length() > 30.0:
			raw_v = Vector3.ZERO   # a teleport, not motion
		_occl_vel = _occl_vel.lerp(Vector3(raw_v.x, 0.0, raw_v.z), 1.0 - exp(-10.0 * delta))
	_occl_prev_pos = base
	if _occl_vel.length_squared() > 0.04:
		him.append(base + _occl_vel * occlusion_anticipation + Vector3(0.0, 0.8, 0.0))
	var ahead: Array[Vector3] = []
	for dd in [ahead_clear_distance.x, ahead_clear_distance.y]:
		if _rail.size() > 1:
			var rp := _rail_at(minf(_rail_s + dd, _rail_length()))
			ahead.append(Vector3(rp.x, base.y + 0.3, rp.z))
		else:
			ahead.append(base + Vector3(0.0, 0.3, -dd))
	# Then what he needs to see ahead: the way (points along the route) and the watched things.
	if _rail.size() >= 2 and _rail_at(_rail_s).distance_to(base) < 6.0:
		for m: float in [3.0, 6.0]:
			him.append(_rail_at(_rail_s + m) + Vector3(0.0, 0.4, 0.0))
	for n in _watched:
		if _interest(n, base) > 0.3 and not (n is LevelGoal or n is SunGate):   # part of a building
			him.append(n.global_position + Vector3(0.0, 1.0, 0.0))
	var k := 1.0 - exp(-OCCLUSION_FADE_RATE * delta)
	for i in _occluders.size():
		var m := _occluders[i]
		if not is_instance_valid(m):
			continue
		var box := _occluder_boxes[i]
		var hit := false
		for p in him:
			hit = hit or box.intersects_segment(from, p + (from - p).normalized() * 0.6)
		if not hit and box.size.y >= tall_building_height:
			for p in ahead:
				hit = hit or box.intersects_segment(from, p + (from - p).normalized() * 0.6)
		var target := occluded_transparency if hit else (0.0 if _occluder_shaded[i] else _occluder_base[i])
		if _occluder_shaded[i]:
			if absf(_occluder_fade[i] - target) > 0.002:
				_occluder_fade[i] = lerpf(_occluder_fade[i], target, k)
				var fading := _occluder_fade[i] > 0.01
				if solid_buildings:
					_set_fade_twins(i, fading)
				m.set_instance_shader_parameter(&"occl_fade", _occluder_fade[i] if fading else 0.0)
		elif absf(m.transparency - target) > 0.002:
			m.transparency = lerpf(m.transparency, target, k)

func _check_idle() -> void:
	if _target == null and _shake_time <= 0.0 and _mode == Mode.FOLLOW and not _is_planning_active:
		set_process(false)
