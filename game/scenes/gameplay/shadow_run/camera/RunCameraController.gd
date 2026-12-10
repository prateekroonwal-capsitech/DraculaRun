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
##   7. Level intro: frames the Goal, holds, then smoothly pans across to Dracula.
##   8. Occlusion fade: dynamically fades obstacles between camera and Dracula.

signal intro_finished

enum Mode {
	FOLLOW,
	PLANNING,
	INTRO,
	DEATH
}

@export_group("Framing & Safe Box")
## Camera height above the ground, meters.
@export var height: float = 9.5
## Distance behind the target along +Z, meters.
@export var distance: float = 5.2
## Downward pitch in degrees (40.0–50.0). Default 45.0.
@export_range(40.0, 50.0) var pitch_degrees: float = 45.0
## Default screen-space anchor X fraction of play view (0.50 = center).
@export_range(0.0, 1.0) var base_anchor_x: float = 0.50
## Default screen-space anchor Y fraction of play view (0.60 = lower-middle, more view ahead).
@export_range(0.0, 1.0) var base_anchor_y: float = 0.60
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
## How fast the lead, the tilt and the rise follow the situation (1/s).
@export var situation_smoothing: float = 2.5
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
## Time to hold camera on the Goal at level start (seconds).
@export var intro_hold_time: float = 0.4
## Shortest pan from Goal to Dracula (seconds); longer levels pan for longer.
@export var intro_pan_time: float = 1.6
## Pan speed (m/s) used to stretch the pan on long levels, so it never swoops.
@export var intro_pan_speed: float = 12.0
## Longest pan (seconds).
@export var intro_pan_max_time: float = 3.2
## Time to blend from current intro pose to start pose when player taps to skip (seconds).
@export var intro_skip_blend_time: float = 0.3
## Longest intro when it flies the level's route (crypt → back along the streets → Dracula).
@export var intro_route_max_time: float = 5.0

@export_group("Camera path")
## The intro glides along the level's camera path (ShadowLevel.camera_rail) at least this high (m),
## and always 2 m above the tallest roof, so nothing comes between the camera and the streets.
@export var intro_cruise_height: float = 15.0
## Extra pitch (deg) while gliding: looks a little more down on the streets.
@export var intro_cruise_extra_pitch: float = 8.0
## Intro speed limit: ground crossing the screen, in screen widths per second.
@export var intro_screens_per_second: float = 1.0
## The intro line is the path averaged over +- this many metres: gentler corners at speed.
@export var intro_path_smoothing: float = 4.0
## A tap during the intro plays the rest of the path this many times faster (no cut).
@export var intro_skip_speed: float = 5.0
## Tilt (extra pitch, deg) limit for looking over houses that would hide Dracula.
@export var tilt_max: float = 18.0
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
@export_range(0.0, 1.0) var occluded_transparency: float = 0.65

@export_group("Debug")
@export var debug_logs: bool = false

# ── State ──────────────────────────────────────────────────────────────────
var _target: Node3D = null
var _mode: Mode = Mode.FOLLOW
const FIELD_CELL := 1.0
var _rail: PackedVector3Array = PackedVector3Array()   # camera path, a point every _rail_step m
var _rail_step: float = 0.5
var _rail_s: float = 0.0                 # Dracula's progress along the path (m)
var _rail_soft: PackedVector3Array = PackedVector3Array()   # the path with gentler corners (intro line)
var _field_origin: Vector2 = Vector2.ZERO
var _field_w: int = 0
var _field_h: int = 0
var _roof: PackedFloat32Array = PackedFloat32Array()   # lowest safe camera height per 1 m cell
var _tilt: PackedFloat32Array = PackedFloat32Array()   # extra pitch so houses south of the cell can't hide him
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

# Occlusion cache: Dictionary of [MeshInstance3D -> original_transparency: float]
var _faded_meshes: Dictionary = {}
var _ray_query: PhysicsRayQueryParameters3D = null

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
	_ray_query = PhysicsRayQueryParameters3D.new()
	# Mask 12: Layer 3 (obstacle, 4) | Layer 4 (shadow_caster, 8)
	_ray_query.collision_mask = 12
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
	if _rail.size() >= 2:
		_play_rail_intro()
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

## Intro along the level's camera path: frames the crypt at the play angle, rises above every roof
## while it glides back along the path (smooth start, steady cruise, smooth stop: the speed is capped
## by how fast the ground crosses the screen) and lands at rest exactly on the play view of Dracula.
func _play_rail_intro() -> void:
	var length := _rail_length()
	var g_pos: Vector3 = _goal_pose.position
	var g_pitch: float = _goal_pose.pitch
	var g_h: float = _goal_pose.height
	var g_anchor: Vector2 = _goal_pose.anchor
	var s_pos: Vector3 = _start_pose.position
	var s_pitch: float = _start_pose.pitch
	var s_h: float = _start_pose.height
	var s_anchor: Vector2 = _start_pose.anchor
	var cruise_h := maxf(intro_cruise_height, _max_roof + 2.0)
	var cruise_pitch := _base_pitch + intro_cruise_extra_pitch
	var seen_w := 2.0 * tan(deg_to_rad(fov) * 0.5) * cruise_h / sin(deg_to_rad(cruise_pitch))
	const RAMP := 0.25
	var dur := clampf(length / maxf(intro_screens_per_second * seen_w * (1.0 - RAMP), 0.1), intro_pan_time, maxf(intro_route_max_time, intro_pan_time))
	var pose_at := func(t: float) -> void:
		var u := _trapezoid(t, RAMP)                  # share of the path covered
		var focus := _rail_smooth(length * (1.0 - u), intro_path_smoothing)
		var lift := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.7, 1.0, t))
		var base_p := lerpf(g_pitch, s_pitch, u)
		var pitch := lerpf(base_p, maxf(base_p, cruise_pitch), lift)
		var base_h := lerpf(g_h, s_h, u)
		var h := lerpf(base_h, maxf(base_h, cruise_h), lift)
		var anchor := g_anchor.lerp(s_anchor, u)
		var p := camera_pos_for_screen_target(focus, anchor.x, anchor.y, h, deg_to_rad(pitch))
		p = g_pos.lerp(p, smoothstep(0.0, 0.15, t))     # leave the crypt view (both poses keep to the level)
		p = p.lerp(s_pos, smoothstep(0.85, 1.0, t))     # and land exactly on the play view
		p.y = h
		_apply_intro_step(p, pitch, _base_distance, h)
	pose_at.call(0.0)
	get_tree().create_timer(intro_hold_time + dur + 2.0, false, false, true).timeout.connect(func() -> void:
		if _mode == Mode.INTRO and not _intro_ended:
			_end_intro()
	)
	_intro_tween = create_tween()
	_intro_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if intro_hold_time > 0.0:
		_intro_tween.tween_interval(intro_hold_time)
	_intro_tween.tween_method(pose_at, 0.0, 1.0, dur)   # linear: the easing is in the path speed
	_intro_tween.finished.connect(_end_intro)

## Share of a path covered at time t (0..1) when the speed ramps up (smoothstep) over `a`, cruises,
## and ramps down over `a`: velocity and acceleration are continuous, start and end at rest.
static func _trapezoid(t: float, a: float) -> float:
	var d: float
	if t < a:
		var x := t / a
		d = a * (x * x * x - 0.5 * x * x * x * x)
	elif t > 1.0 - a:
		var y := (1.0 - t) / a
		d = (1.0 - a) - a * (y * y * y - 0.5 * y * y * y * y)
	else:
		d = 0.5 * a + (t - a)
	return clampf(d / (1.0 - a), 0.0, 1.0)

func _intro_pan_duration(goal_pos: Vector3, start_pos: Vector3) -> float:
	var dist := Vector2(goal_pos.x - start_pos.x, goal_pos.z - start_pos.z).length()
	return clampf(dist / maxf(intro_pan_speed, 0.1), maxf(intro_pan_time, 0.05), maxf(intro_pan_max_time, intro_pan_time))

## `instant` (Retry): cut straight to the start pose instead of blending from the goal.
func skip_intro(instant: bool = false) -> void:
	if _mode != Mode.INTRO or _intro_ended or _is_skipping_intro:
		return
	_log("skip_intro (instant=%s)" % str(instant))
	_is_skipping_intro = true
	if instant or _intro_tween == null or not _intro_tween.is_valid():
		_end_intro()
		return
	_intro_tween.set_speed_scale(maxf(intro_skip_speed, 1.0))   # the rest of the path, fast: no cut

func _end_intro() -> void:
	if _intro_ended or _mode != Mode.INTRO:
		return
	_intro_ended = true
	_is_skipping_intro = false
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
	match _mode:
		Mode.FOLLOW:
			if _target:
				_update_follow(delta)

		Mode.INTRO:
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
		_update_occlusion_fade()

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
	var k := 1.0 - exp(-situation_smoothing * delta)
	_lead = _lead.lerp(fr.lead, k)
	_extra_pitch = lerpf(_extra_pitch, fr.extra_pitch, k)
	var up: float = fr.extra_h
	_extra_h = lerpf(_extra_h, up, 1.0 - exp(-situation_smoothing * (3.0 if up > _extra_h else 1.0) * delta))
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

func _apply() -> void:
	var follow := _mode == Mode.FOLLOW
	global_position = Vector3(_focus_pos.x, _focus_pos.y + _cur_height + (_extra_h if follow else 0.0), _focus_pos.z + _cur_distance)
	global_rotation = Vector3(deg_to_rad(-(_cur_pitch + (_extra_pitch if follow else 0.0))), 0.0, 0.0)

## Level data for the path camera: its path (ShadowLevel.camera_rail) and the buildings
## (ShadowLevel.building_boxes) it must keep above and look over. Builds two small 1 m maps once:
## the lowest safe camera height, and the extra pitch that sees Dracula over houses south of him.
func set_level_layout(rail: PackedVector3Array, boxes: Array[AABB], bounds: Rect2) -> void:
	_rail = rail
	_rail_step = maxf(rail[0].distance_to(rail[1]), 0.05) if rail.size() >= 2 else 0.5
	_rail_s = 0.0
	# Intro line: the path averaged over a symmetric window (shrinking to nothing at both ends), twice.
	_rail_soft = rail
	var k := int(round(intro_path_smoothing / _rail_step))
	for pass_ in 2:
		var src := _rail_soft
		var out := PackedVector3Array()
		out.resize(src.size())
		for i in src.size():
			var w := mini(k, mini(i, src.size() - 1 - i))
			var sum := Vector3.ZERO
			for d in range(-w, w + 1):
				sum += src[i + d]
			out[i] = sum / float(2 * w + 1)
		_rail_soft = out
	var area := bounds.grow(14.0)   # the camera sits up to ~10 m south of what it frames
	_field_origin = area.position
	_field_w = int(ceil(area.size.x / FIELD_CELL)) + 1
	_field_h = int(ceil(area.size.y / FIELD_CELL)) + 1
	_roof = PackedFloat32Array()
	_roof.resize(_field_w * _field_h)
	_tilt = PackedFloat32Array()
	_tilt.resize(_field_w * _field_h)
	_max_roof = 0.0
	var ray0 := _base_ray_angle()
	for b in boxes:
		var top := b.end.y
		_max_roof = maxf(_max_roof, top)
		_stamp_max(_roof, Rect2(b.position.x - 1.0, b.position.z - 1.0, b.size.x + 2.0, b.size.z + 2.0), top + roof_clearance)
		var eff := minf(top, _base_height) - 0.8   # see his chest (0.8 m) over the box
		if minf(b.size.x, b.size.z) < 0.8 or eff <= 0.0:
			continue   # posts and lamps hide nothing
		var reach := eff / tan(deg_to_rad(ray0))   # further north the play view already sees over it
		var gx0 := _cell_x(b.position.x - 0.6)
		var gx1 := _cell_x(b.end.x + 0.6)
		for gz in range(_cell_z(b.position.z - reach), _cell_z(b.position.z) + 1):
			var dist := b.position.z - (_field_origin.y + (gz + 0.5) * FIELD_CELL)
			if dist < 0.3:
				continue
			var need := minf(rad_to_deg(atan(eff / dist)) - ray0, tilt_max)
			if need <= 0.0:
				continue
			for gx in range(gx0, gx1 + 1):
				var i := gz * _field_w + gx
				_tilt[i] = maxf(_tilt[i], need)
	_roof = _filter(_roof, 2, true)     # widen the roof map first so the blur never lowers a roof
	for n in 2:
		_roof = _filter(_roof, 1, false)
		_tilt = _filter(_tilt, 1, false)

## Angle (deg below the horizon) of the ray from the camera to Dracula in the base play view.
func _base_ray_angle() -> float:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1080.0, 1920.0)
	var play := get_play_view_rect()
	var ndc_y := (vp.y - 2.0 * (play.position.y + play.size.y * base_anchor_y)) / vp.y
	var vfov := 2.0 * atan(tan(deg_to_rad(fov) * 0.5) / (vp.x / vp.y))
	return _base_pitch - rad_to_deg(atan(ndc_y * tan(vfov * 0.5)))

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

## Play-view targets for Dracula at `tp` (path progress `s`): screen lead along the camera path
## (fading out when he is far from it), tilt over houses south of him, and the rise that keeps the
## camera above the roofs under it.
func _framing(tp: Vector3, s: float, play_rect: Rect2) -> Dictionary:
	var lead := Vector2.ZERO
	if _rail.size() >= 2:
		var on := _rail_at(s)
		var near := 1.0 - smoothstep(3.0, 7.0, Vector2(on.x - tp.x, on.z - tp.z).length())
		var dir := _rail_dir(s)
		lead = Vector2(-dir.x * play_rect.size.x, -dir.z * play_rect.size.y) * rail_lead_screen * near
	var soft := _soft_rect(play_rect)
	var ax := clampf(play_rect.position.x + play_rect.size.x * base_anchor_x + lead.x, soft.position.x, soft.end.x)
	var ay := clampf(play_rect.position.y + play_rect.size.y * base_anchor_y + lead.y, soft.position.y, soft.end.y)
	var extra_pitch := _field(_tilt, tp.x, tp.z)
	var pitch_r := deg_to_rad(_base_pitch + extra_pitch)
	var cam := camera_pos_for_screen_target(tp, ax, ay, _base_height, pitch_r)
	var need := _field(_roof, cam.x, cam.z)
	if need > _base_height:   # the camera's spot moves as it rises: check once more there
		cam = camera_pos_for_screen_target(tp, ax, ay, need, pitch_r)
		need = maxf(need, _field(_roof, cam.x, cam.z))
	return {"lead": lead, "anchor": Vector2(ax, ay), "extra_pitch": extra_pitch, "extra_h": maxf(0.0, need - _base_height)}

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

## The intro line at path distance s: Catmull-Rom through the smoothed path (continuous speed).
func _rail_smooth(s: float, _w: float = 0.0) -> Vector3:
	var n := _rail_soft.size()
	if n < 2:
		return _rail_at(s)
	var f := clampf(s / _rail_step, 0.0, n - 1.0)
	var i := mini(int(f), n - 2)
	var t := f - i
	var p0 := _rail_soft[maxi(i - 1, 0)]
	var p1 := _rail_soft[i]
	var p2 := _rail_soft[i + 1]
	var p3 := _rail_soft[mini(i + 2, n - 1)]
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t)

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

func _update_occlusion_fade() -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return

	var start := global_position
	var end := _target.global_position + Vector3(0.0, 0.8, 0.0)
	_ray_query.from = start
	_ray_query.to = end

	var hit := space.intersect_ray(_ray_query)
	var active_mesh: MeshInstance3D = null

	if not hit.is_empty() and hit.collider != null:
		var col: Node = hit.collider
		active_mesh = _find_mesh_in(col)

	# Restore transparency on meshes no longer hit
	var to_remove: Array[MeshInstance3D] = []
	for mesh in _faded_meshes.keys():
		if mesh != active_mesh:
			if is_instance_valid(mesh):
				mesh.transparency = lerpf(mesh.transparency, _faded_meshes[mesh], 0.2)
				if absf(mesh.transparency - _faded_meshes[mesh]) < 0.05:
					mesh.transparency = _faded_meshes[mesh]
					to_remove.append(mesh)
			else:
				to_remove.append(mesh)

	for m in to_remove:
		_faded_meshes.erase(m)

	# Fade in occluding mesh
	if active_mesh != null and is_instance_valid(active_mesh):
		if not _faded_meshes.has(active_mesh):
			_faded_meshes[active_mesh] = active_mesh.transparency
		active_mesh.transparency = lerpf(active_mesh.transparency, occluded_transparency, 0.25)

func _find_mesh_in(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
	if node.get_parent():
		if node.get_parent() is MeshInstance3D:
			return node.get_parent() as MeshInstance3D
		for sib in node.get_parent().get_children():
			if sib is MeshInstance3D:
				return sib as MeshInstance3D
	return null

func _check_idle() -> void:
	if _target == null and _shake_time <= 0.0 and _mode == Mode.FOLLOW and not _is_planning_active:
		set_process(false)
