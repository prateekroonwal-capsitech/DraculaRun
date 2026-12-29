class_name DraculaController
extends PlayerController3D

## Dracula — moves only when told to: ShadowRunFeature hands him a path of world
## points (from ShadeGrid A*) and he walks it (runs if it is long), hopping over
## flagged sunlit gaps, turning smoothly toward his heading. He never decides on his
## own where to go. Burn feedback and the sunlight death (flare → ash, the cloak drops) are
## driven from the exposure meter by the feature.
## Visual parts live in Dracula.tscn / BurnFX.tscn / DeathFX.tscn (assigned via exports).
## The animated model is DraculaVisual.tscn (under Visual): each physics frame it gets his
## real ground speed and blends Idle / Walk / Run; turning is done here (turn_speed_degrees).

## Reached the last point of the current path.
signal arrived
## Emitted after the death animation completes. cause is "sunlight" or "caught".
signal death_finished(cause: String)

enum State { IDLE, ACTIVE, DYING, DEAD }

@export_group("Movement")
@export var walk_speed: float = 5.0
## Full run (m/s): a long path, or the move stick pushed all the way. Keep LevelSolver.run_speed
## and level/patrol_check.tres dracula_speed equal to this.
@export var run_speed: float = 7.2
## Move stick: walking speed (m/s) at the lightest push and at the run push (ShadowRunFeature
## stick_run_push); past that the speed rises smoothly to run_speed at a full push.
@export var stick_walk_speeds: Vector2 = Vector2(0.8, 2.7)
## In full sunlight he only walks (m/s), however hard he is pushed: with ShadowSensor.burn_rate he gets over some 3 m of sun, so no
## puzzle can be run through. Half in the sun, half as much slower.
@export var sun_speed: float = 1.3
## Paths longer than this (meters) are run instead of walked.
@export var run_threshold: float = 2.0
## Speed gained/lost per second (m/s²): snappy start, short brake into the last cell.
@export var acceleration: float = 45.0
## Easing off to a lower cruise speed (run → walk on the stick, into a curve), m/s²: gentle, so
## he slows over about half a second. Stopping at a shade edge brakes at `acceleration`.
@export var slow_down_rate: float = 9.0
## Coming to rest when the stick is let go, m/s²: a full run takes about half a second. He brakes
## harder when his path (always in shade) is shorter than that.
@export var release_rate: float = 12.0
## Look-ahead distance along the smoothed path for continuous steering (m).
@export var look_ahead_distance: float = 0.6
## Seconds per hop, whatever its length (keeps hops quick at any speed).
@export var hop_time: float = 0.3
@export var hop_height: float = 0.55
## A wider strip of sun (m) he runs over, smoking, instead of hopping it.
@export var longest_hop: float = 1.2

@export_group("Turning")
## Turning is a critically damped spring on his heading: it eases into and out of every turn at
## any frame rate. Its natural frequency (1/s): higher = snappier. Pivots use pivot_response.
@export var turn_response: float = 11.0
@export var pivot_response: float = 16.0
## Max turn rate toward his path direction, degrees per second (no lean, no tilt).
@export var turn_speed_degrees: float = 540.0
## In a curve he slows to this share of his speed when 90° off his path (a sharp corner),
## so he leans into it instead of sliding sideways.
@export_range(0.1, 1.0) var corner_speed_share: float = 0.4
## While pivoting he marks time at this animation speed (m/s), stepping round instead of sliding.
@export var pivot_step_speed: float = 0.9
## Direction changes bigger than this (degrees) are turned almost in place first,
## so he never runs sideways or swings wide.
@export_range(30.0, 180.0) var turn_in_place_angle: float = 100.0
## ...and he sets off again once he faces within this many degrees of the path.
@export_range(1.0, 90.0) var turn_in_place_release: float = 20.0
## Speeds below this (m/s) ignore facing direction changes so he doesn't spin in place.
@export var min_move_speed_for_facing: float = 0.2

@export_group("Scene parts")
## Heading, hop, flinch and death transforms are applied to this node.
@export var visual: Node3D
## The animated model (child of `visual`).
@export var body_visual: DraculaVisual
@export var smoke: CPUParticles3D
@export var embers: CPUParticles3D
@export var flare_light: OmniLight3D
@export var ash: CPUParticles3D
@export var bats: CPUParticles3D
@export var lone_bat: CPUParticles3D
## Foot-level footprint the ShadowSensor ray-casts from (matches ShadeGrid's
## ground-point rule, so "standing on a shaded cell" = "not burning").
@export var sample_points: Array[Node3D] = []
## materials/dracula/dracula_rim.tres (next_pass of every surface material); its burn `intensity` is animated.
@export var rim_material: ShaderMaterial

@export_group("Burn feedback")
@export var burn_rim_max: float = 2.4
@export var burn_light_max: float = 2.5
## The ring over his head while he burns.
@export var burn_ring: MeshInstance3D
## Seconds between the taps while he burns: at first, and just before he is ash.
@export var burn_haptic_interval := Vector2(0.45, 0.12)

@export_group("Death animation")
@export var flare_time: float = 0.28
@export var flare_rim_intensity: float = 3.0
@export var flare_light_energy: float = 5.0
## Seconds for the glowing edge to eat him from his feet to his head.
@export var disintegrate_time: float = 0.75
@export var cloak_fall_time: float = 0.3
@export var ash_linger_time: float = 0.4

@export_group("Hiding")
## Seconds he ducks and turns to the hiding spot before he leaps.
@export var hide_duck_time: float = 0.1
## Seconds of the leap into / out of it.
@export var hide_time: float = 0.3
## How high he leaps (m).
@export var hide_leap: float = 0.8
## How far his visual moves toward the spot's centre (0..1).
@export var hide_tuck: float = 0.85
## Visual scale at the end of the leap (then the model is hidden).
@export var hide_scale: float = 0.4

@export_group("Bat flight")
## The flock he turns into, and the ring where he would land.
@export var flight: BatFlight
## How fast the flock crosses the sun (m/s).
@export var flight_speed: float = 8.0

@export_group("Crypt door")
## How far from the door he stands to push or pull it (m).
@export var door_reach: float = 0.62
## How far behind the door he walks before it falls shut (m).
@export var door_inside: float = 1.15
@export var door_walk_speed: float = 2.0
## Seconds he is busy with a locked door before the stick moves him again.
@export var door_try_time: float = 1.75
## Where he stands to pull at the lock: m beside it, m in front of the door.
@export var door_beside := Vector2(0.48, 0.38)

@export_group("Left standing")
## After this long without a step he passes the time: his nails, his cloak, a yawn, one after the other (s).
@export var bored_after: float = 6.0
## How far he turns towards the camera for it. Under turn_in_place_angle, so he can still walk straight on at once.
@export_range(0.0, 95.0) var bored_turn: float = 90.0

@export_group("Caught animation")
## Seconds to spin up inside his cloak before he bursts into bats.
@export var caught_spin_time: float = 0.55
@export var caught_spin_turns: float = 2.0
@export var caught_vanish_time: float = 0.1
@export var caught_linger_time: float = 0.7

@export_group("Feel")
@export var no_cue_degrees: float = 22.0
@export var flinch_degrees: float = 14.0

@export_group("Audio")
@export var hop_sfx: AudioStream
## Burn sound: repeats (same pitch, one copy, each play finishes) while he stands in sunlight.
@export var sizzle_sfx: AudioStream
## Player for sizzle_sfx (BurnAudio in Dracula.tscn; its volume_db sets the loudness).
@export var burn_audio: AudioStreamPlayer
@export var death_sting_sfx: AudioStream

var _haptics: HapticsManager
var _state: State = State.IDLE
var _points: PackedVector3Array = PackedVector3Array()
var _hops: Array[bool] = []
var _index: int = 0             # next point to reach
var _speed: float = 0.0          # cruise speed for the current path
var _brake_rate: float = 45.0    # how hard he brakes into the end of this path (m/s²)
var _cur_speed: float = 0.0      # actual speed (accelerates toward _speed)
var _seg_from: Vector3
var _seg_len: float = 0.0
var _seg_travel: float = 0.0
var _heading: float = 0.0
var _turning_in_place: bool = false
var _turn_vel: float = 0.0       # heading spring velocity (rad/s)
var _exposure: float = 0.0
var _exposure_rising: bool = false
var _lit: float = 0.0             # how much of him is in the sun now (0..1)
var _haptic_timer: float = 0.0
var _cue_tween: Tween
var _land_tween: Tween
var _drag_active: bool = false
var _drag_clamped_at_edge: bool = false
var _ground_velocity: Vector3 = Vector3.ZERO
var _hidden: bool = false
var _hold_left: float = 0.0       # s he still holds still, facing his victim or a locked door
var _hold_speed: float = 0.0      # his legs meanwhile, m/s
var _hide_tween: Tween
var _hide_offset := Vector3.ZERO  # from him to where he dives in
var _leap: float = 0.0            # 0 = on his feet, 1 = inside the hiding spot
var _still: float = 0.0           # s he has stood, and since bored_after what he does about it
var _bored_end: float = INF       # ... until then
var _bored_count: int = 0
var _rest_heading: float = 0.0    # where he looked before he grew bored

func inject_services(registry: Node) -> void:
	if not registry:
		return
	_haptics = registry.get_service(&"haptics") as HapticsManager
	super.inject_services(registry)

## Explicit wiring for tests / runtime creation (HapticsManager is not in the base contract).
func inject_haptics(haptics: HapticsManager) -> void:
	_haptics = haptics

func _on_ready() -> void:
	burn_audio.stream = sizzle_sfx
	if AudioServer.get_bus_index("SFX") >= 0:
		burn_audio.bus = "SFX"   # same bus as AudioManager's sound effects
	# dracula_rim.tres is a shared resource that survives scene reloads: reset it.
	rim_material.set_shader_parameter("intensity", 0.0)
	# The flames light him alone, on a layer of his own: whatever else a light reaches needs a shader version of its
	# own, compiled as he catches fire. painted_surface.gdshader adds the glow to the ground and walls itself.
	body_visual.mesh.layers |= 4
	flare_light.light_cull_mask = 4
	_set_flare(0.0)

# ── Public API (called by ShadowRunFeature) ───────────────────────────────

func activate() -> void:
	if _state == State.IDLE:
		_state = State.ACTIVE

func is_active() -> bool:
	return _state == State.ACTIVE

func is_dead_or_dying() -> bool:
	return _state == State.DYING or _state == State.DEAD

func is_moving() -> bool:
	return _index < _points.size()

## True while he holds still (a bite, a locked door): follow_path() is refused.
func is_busy() -> bool:
	return _hold_left > 0.0

## The way he looks, as the stick would point there (x = right, y = towards the camera).
func facing() -> Vector2:
	var ahead := _rest_heading if _still > 0.0 else _heading   # bored, he turns to the camera: that is not his way
	return Vector2(-sin(ahead), -cos(ahead))

func get_ground_velocity() -> Vector3:
	return _ground_velocity

func get_cur_speed() -> float:
	return _cur_speed

func get_sample_points() -> Array[Node3D]:
	return sample_points

## Bite `victim_pos`: stops, turns to face it, steps in to `reach` metres and plays the bite.
## The stick is ignored while it lasts (`duration` s).
func play_bite(victim_pos: Vector3, reach: float = 0.65, duration: float = 0.75) -> void:
	if _state != State.ACTIVE:
		return
	_step_up_to(victim_pos, reach, duration)
	body_visual.play_bite()

## Where he stands to pull at the lock: beside it (-1 left, 1 right), so that we see both. Free and in the shade in every level.
func beside_lock(goal: LevelGoal, side: float) -> Vector3:
	return goal.door_position() + goal.global_basis * Vector3(side * door_beside.x, 0.0, door_beside.y)

## The crypt is locked: he walks up beside the lock, takes hold of it and pulls, twice short, then with his whole weight. It holds,
## his hands slip, he turns to us and shakes his head. The stick works again door_try_time s after he got there.
func try_door(goal: LevelGoal) -> void:
	if _state != State.ACTIVE:
		return
	var side := _side_of(goal)
	var stand := beside_lock(goal, side)
	_hold_still(Vector3.ZERO, INF)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_walk_over(tw, global_position, stand, goal.door_position() + goal.global_basis.z * 0.2 - stand)
	tw.tween_callback(func() -> void:
		_hold_left = door_try_time
		body_visual.grip.hold(goal.grips.bind(side), 0.12)
		body_visual.play_clip(&"TryDoor"))
	tw.tween_interval(0.13)
	# How far he leans back, how far the lock comes, how long he hangs on it. In time with the clip; his feet stay where they are.
	for pull: Vector3 in [Vector3(0.13, 0.25, 0.0), Vector3(0.17, 0.32, 0.0), Vector3(0.26, 0.6, 0.34)]:
		tw.tween_callback(goal.rattle.bind(side, pull.y, pull.z))
		if _haptics:
			tw.tween_callback(_haptics.light)
		tw.tween_property(visual, "rotation:x", pull.x, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if pull.z > 0.0:
			tw.tween_method(func(t: float) -> void: visual.rotation.x = pull.x + 0.02 * sin(t * 75.0), 0.0, pull.z, pull.z)
			tw.tween_callback(body_visual.grip.let_go.bind(0.08))
		tw.tween_property(visual, "rotation:x", -0.1 if pull.z > 0.0 else 0.03, 0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(visual, "rotation:x", 0.0, 0.12)   # his hands have slipped off
	_turn_round(tw, goal.global_basis.z)

## The side of the lock he comes from: -1 left, 1 right.
func _side_of(goal: LevelGoal) -> float:
	return 1.0 if goal.global_basis.x.dot(global_position - goal.door_position()) >= 0.0 else -1.0

## Adds to `tw`: he turns the way he goes, walks from `from` to `to`, and there turns towards `look`.
func _walk_over(tw: Tween, from: Vector3, to: Vector3, look: Vector3) -> void:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if way.length() > 0.1:
		_turn_round(tw, way)
		tw.tween_callback(_step.bind(door_walk_speed))
		tw.tween_property(self, "global_position", to, way.length() / door_walk_speed)
	_turn_round(tw, look)

## Adds to `tw`: he turns on the spot, his feet stepping, the longer the further.
func _turn_round(tw: Tween, to: Vector3) -> void:
	tw.tween_callback(func() -> void:
		_heading = atan2(-to.x, -to.z)
		var far := angle_difference(visual.rotation.y, _heading)
		_step(0.9 if absf(far) > 0.3 else 0.0))
	tw.tween_method(func(t: float) -> void: visual.rotation.y = lerp_angle(visual.rotation.y, _heading, t * t), 0.0, 1.0, 0.24)
	tw.tween_callback(_step.bind(0.0))

func _step(speed: float) -> void:
	_hold_speed = speed
	body_visual.set_motion(speed)

## Level won: he walks up to the crypt, turns the key if there is a lock, pushes the door open and goes in; it falls shut behind him.
## The tween finishes as the door shuts.
func enter_door(goal: LevelGoal) -> Tween:
	var door := goal.door_position()
	var into := -goal.global_basis.z
	halt()
	burn_ring.hide()
	var stand := door - into * door_reach
	var from := global_position
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if goal.is_locked():
		var side := _side_of(goal)
		from = beside_lock(goal, side)
		_walk_over(tw, global_position, from, door - into * 0.2 - from)
		tw.tween_callback(func() -> void:
			body_visual.grip.hold(goal.key_grips.bind(side), 0.1)
			body_visual.play_clip(&"TurnKey")
			goal.unlock(side))
		tw.tween_interval(goal.KEY_TIME)
		tw.tween_callback(func() -> void:
			body_visual.grip.let_go(0.1)
			if _haptics:
				_haptics.medium())
	_walk_over(tw, from, stand, into)
	tw.tween_callback(body_visual.play_clip.bind(&"OpenDoor"))
	tw.tween_interval(0.3)   # his hands reach the leaves
	tw.tween_callback(func() -> void:
		goal.swing(true)
		if _haptics:
			_haptics.medium())
	tw.tween_interval(0.25)
	tw.tween_callback(_step.bind(door_walk_speed))
	tw.tween_property(self, "global_position", door + into * door_inside, (door_reach + door_inside) / door_walk_speed)
	tw.tween_callback(func() -> void:
		_step(0.0)
		goal.swing(false))
	tw.tween_interval(goal.shut_time)
	tw.tween_callback(body_visual.mesh.hide)
	return tw

## Stops, turns to `at` and steps in to `reach` metres from it; he holds still for `duration` s.
func _step_up_to(at: Vector3, reach: float, duration: float) -> void:
	var to := Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	_hold_still(to, duration)
	if to.length() > reach:
		create_tween().tween_property(self, "global_position", global_position + to * (1.0 - reach / to.length()), 0.22) \
			.set_delay(0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Stops, turns along `to` and holds still for `duration` s.
func _hold_still(to: Vector3, duration: float) -> void:
	_points.clear()
	_index = 0
	_cur_speed = 0.0
	_turn_vel = 0.0
	_turning_in_place = false
	_hold_left = duration
	if to.length() > 0.01:
		_heading = atan2(-to.x, -to.z)
		var face := visual.rotation.y + angle_difference(visual.rotation.y, _heading)
		create_tween().tween_property(visual, "rotation:y", face, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Places Dracula without animation (level start).
func place_at(world: Vector3, facing_radians: float = 0.0) -> void:
	global_position = world
	_heading = facing_radians
	_still = 0.0
	_turn_vel = 0.0
	visual.rotation = Vector3(0.0, _heading, 0.0)
	_points.clear()
	_index = 0
	_cur_speed = 0.0
	_ground_velocity = Vector3.ZERO
	_turning_in_place = false
	_drag_active = false
	_drag_clamped_at_edge = false
	_hidden = false
	_hold_left = 0.0
	if _hide_tween:
		_hide_tween.kill()
	body_visual.mesh.visible = true
	_set_leap(0.0)
	visual.position = Vector3.ZERO
	body_visual.reset_to_idle()
	reset_physics_interpolation()

## Sets drag state and whether destination is clamped at a shadow edge.
## Mid-drag in open shade, arrival deceleration is suppressed so he runs continuously.
func set_drag_state(active: bool, clamped_at_edge: bool = false) -> void:
	_drag_active = active
	_drag_clamped_at_edge = clamped_at_edge

## Follow `points` (world positions, first = the first cell to step into).
## hops[i] = true makes the step into points[i] a hop. `run` forces run speed
## (a hard stick push); otherwise long paths run and short ones walk.
## Calling it while moving re-routes in place: speed and heading carry over, so
## frequent re-paths (the move stick) stay smooth.
func follow_path(points: PackedVector3Array, hops: Array[bool], run: bool = false) -> void:
	if _state != State.ACTIVE or points.is_empty() or _hold_left > 0.0:
		return
	var length := 0.0
	var prev := global_position
	for p in points:
		length += prev.distance_to(p)
		prev = p
	_speed = run_speed if run or length > run_threshold else walk_speed
	if not is_moving():
		_cur_speed = 0.0   # re-routes keep their momentum
	_points = points
	_hops = hops
	_index = 0
	_brake_rate = acceleration
	_begin_segment()

## True while a hop is still ahead on the current path (or under way).
func has_pending_hop() -> bool:
	for i in range(_index, _hops.size()):
		if _hops[i]:
			return true
	return false

## Slow to a stop along the current path (move stick released or centred), within `room` metres. A hop already under
## way lands first; a hop not yet started is dropped.
func stop_soon(room: float = INF) -> void:
	if not is_moving():
		return
	_drag_active = false
	_trim_path(minf(room, maxf(0.3, _cur_speed * _cur_speed / (2.0 * release_rate))))
	if is_moving() and not has_pending_hop():
		_brake_rate = clampf(_cur_speed * _cur_speed / (2.0 * maxf(_remaining_distance(), 0.01)), 4.0, acceleration)

## Cut the current path `d` metres ahead of him (or before the next hop).
func _trim_path(d: float) -> void:
	var pos := global_position
	for i in range(_index, _points.size()):
		if _hops[i]:
			_points.resize(i + 1 if i == _index else i)
			_hops.resize(_points.size())
			return
		var seg := Vector2(_points[i].x - pos.x, _points[i].z - pos.z).length()
		if seg >= d:
			var p := pos.lerp(_points[i], d / maxf(seg, 0.0001))
			_points.resize(i + 1)
			_hops.resize(i + 1)
			_points[i] = Vector3(p.x, _points[i].y, p.z)
			return
		d -= seg
		pos = _points[i]

## Stop at the next waypoint (used when a sun drag starts mid-move).
func stop_at_next_waypoint() -> void:
	if is_moving():
		_points.resize(_index + 1)
		_hops.resize(_index + 1)

## Hop landing (feel, medium tier without hit-stop): squash wide and low, spring back past 1.
func _land_squash() -> void:
	if _land_tween:
		_land_tween.kill()
	visual.scale = Vector3(1.16, 0.8, 1.16)
	_land_tween = create_tween()
	_land_tween.tween_property(visual, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _haptics:
		_haptics.light()

## Short head-shake: "can't go there".
func play_no_cue() -> void:
	var base := _heading
	var a := deg_to_rad(no_cue_degrees)
	_kick_cue(func(tw: Tween) -> void:
		tw.tween_property(visual, "rotation:y", base + a, 0.07)
		tw.tween_property(visual, "rotation:y", base - a, 0.12)
		tw.tween_property(visual, "rotation:y", base, 0.08))
	if _haptics:
		_haptics.light()

## Recoil from the sun (the guard refused a sun move).
func play_flinch() -> void:
	_kick_cue(func(tw: Tween) -> void:
		tw.tween_property(body_visual, "rotation:x", deg_to_rad(flinch_degrees), 0.06)
		tw.tween_property(body_visual, "rotation:x", 0.0, 0.18))
	if _haptics:
		_haptics.light()

## The sun is right in front of him: he throws an arm before his face and leans back from it.
func shy_back() -> void:
	if _state == State.ACTIVE and _hold_left <= 0.0:
		_still = minf(_still, 0.001)
		_bored_end = INF
		body_visual.play_clip(&"Flinch")

## exposure 0..100, fraction = lit sample points / total this frame.
func set_burn_state(exposure: float, exposure_fraction: float) -> void:
	_exposure_rising = exposure_fraction > 0.0 and exposure > 0.5
	_lit = exposure_fraction
	_exposure = exposure
	var k := clampf(exposure / 100.0, 0.0, 1.0)
	burn_ring.visible = k > 0.02
	burn_ring.set_instance_shader_parameter("time_left", k)
	rim_material.set_shader_parameter("intensity", k * burn_rim_max)
	_set_flare(k * burn_light_max)
	smoke.emitting = k > 0.04
	embers.emitting = k > 0.25
	# CPUParticles3D has no amount_ratio: scale intensity through the color multiplier
	# (multiplies the color ramp authored in BurnFX.tscn) and the emission speed.
	smoke.color = Color(1.0, 1.0, 1.0, clampf(0.3 + k, 0.0, 1.0))
	embers.color = Color(1.0, 1.0, 1.0, k)
	smoke.speed_scale = 0.6 + k

## Sunlight: he reels round to face the camera, arms up; a glowing edge eats him from the feet up into blown ash, his empty cloak
## drops and one bat escapes.
func play_burn_death() -> void:
	if not _begin_death():
		return
	smoke.emitting = true
	embers.emitting = true
	body_visual.pose_shield(flare_time)
	var tw := create_tween()
	# 1) flare bright
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to_cam := cam.global_position - global_position
		var face := visual.rotation.y + angle_difference(visual.rotation.y, atan2(-to_cam.x, -to_cam.z))
		tw.tween_property(visual, "rotation:y", face, flare_time).set_trans(Tween.TRANS_SINE)
		tw.parallel()
	tw.tween_method(_set_rim, burn_rim_max, flare_rim_intensity, flare_time)
	tw.parallel().tween_method(_set_flare, flare_light.light_energy, flare_light_energy, flare_time)
	# 2) burn to ash
	tw.tween_callback(func() -> void:
		body_visual.start_ash()
		ash.lifetime = maxf(disintegrate_time, 0.1)
		ash.restart()
		smoke.emitting = false
	)
	tw.tween_method(_set_burn_height, -0.2, 2.15, disintegrate_time)
	tw.parallel().tween_method(_set_rim, flare_rim_intensity, 0.5, disintegrate_time)
	tw.parallel().tween_method(_set_flare, flare_light_energy, 0.0, disintegrate_time + 0.15)
	# 3) the empty cloak drops
	tw.tween_callback(func() -> void: embers.emitting = false)
	tw.tween_property(visual, "scale", Vector3(1.3, 0.07, 1.5), cloak_fall_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(lone_bat.restart)
	tw.tween_interval(ash_linger_time)
	tw.tween_callback(_finish_death.bind("sunlight"))

## The burn's light: on him, and through `burn_light` on the painted ground and walls round him.
func _set_flare(energy: float) -> void:
	flare_light.light_energy = energy
	flare_light.visible = energy > 0.001   # at zero it lights nothing but a phone still works it out
	var at := flare_light.global_position
	RenderingServer.global_shader_parameter_set(&"burn_light", Vector4(at.x, at.y, at.z, energy))

func _set_rim(intensity: float) -> void:
	rim_material.set_shader_parameter("intensity", intensity)

func _set_burn_height(height: float) -> void:
	body_visual.set_ash_height(height)
	ash.position.y = clampf(height, 0.1, 1.8)

## Shared start of both deaths. False when he is already dying.
func _begin_death() -> bool:
	if is_dead_or_dying():
		return false
	if _land_tween:
		_land_tween.kill()   # the landing squash must not undo the scale animation
	if _cue_tween and _cue_tween.is_valid():
		_cue_tween.kill()
	burn_audio.stop()
	burn_ring.hide()
	_state = State.DYING
	_points.clear()
	_index = 0
	if _haptics:
		_haptics.heavy()
	if _audio and death_sting_sfx:
		_audio.play_sfx(death_sting_sfx)
	return true

## Into a hiding spot: he stops, turns to it and ducks, leaps with his cloak flying and dives in; then the model is
## hidden, HideSpot shows its own "hidden" icon and `inside` is called.
func hide_in(spot_center: Vector3, inside: Callable = Callable()) -> void:
	if _land_tween:
		_land_tween.kill()   # the landing squash must not undo this scale animation
	_hidden = true
	_points.clear()
	_index = 0
	_cur_speed = 0.0
	body_visual.set_motion(0.0)
	body_visual.play_act(&"Hide")
	var to := Vector3(spot_center.x - global_position.x, 0.0, spot_center.z - global_position.z)
	_hide_offset = to * hide_tuck
	var from := _heading
	var face := atan2(-to.x, -to.z)
	_new_hide_tween()
	_hide_tween.tween_method(func(t: float) -> void: _heading = lerp_angle(from, face, t), 0.0, 1.0, hide_duck_time)
	_hide_tween.tween_callback(_whoosh)
	_hide_tween.tween_method(_set_leap, _leap, 1.0, hide_time)
	_hide_tween.tween_callback(body_visual.mesh.hide)   # not `visual`: his light hangs there, and without it a phone compiles every shader on screen again
	if inside.is_valid():
		_hide_tween.tween_callback(inside)

## Out of the hiding spot again: he bursts out, cloak thrown open, and lands where he stood. He can be walked at once.
func leave_hiding() -> void:
	if not _hidden:
		return
	_hidden = false
	body_visual.mesh.visible = true
	body_visual.play_act(&"Unhide")
	_whoosh()
	_new_hide_tween()
	_hide_tween.tween_method(_set_leap, _leap, 0.0, hide_time)
	_hide_tween.tween_callback(_land_squash)

## With the bat of a bite: he leaps, bursts into bats, flies over the sun to `land` and is himself again there; then `landed`
## is called. On the way he touches nothing: no door, no key.
func fly_to(land: Vector3, landed: Callable) -> void:
	var way := Vector3(land.x - global_position.x, 0.0, land.z - global_position.z)
	var layer := collision_layer
	hide_in(global_position + way.normalized() * 0.8, func() -> void:
		collision_layer = 0
		if _haptics:
			_haptics.medium()
		_new_hide_tween()
		_hide_tween.tween_property(self, "global_position", land, way.length() / flight_speed)
		_hide_tween.parallel().tween_method(flight.set_flying, 0.0, 1.0, way.length() / flight_speed)
		_hide_tween.tween_callback(func() -> void:
			collision_layer = layer
			_hide_offset = -_hide_offset   # he comes out of the flock still going forward
			leave_hiding()
			landed.call()))

func _new_hide_tween() -> void:
	if _hide_tween and _hide_tween.is_valid():
		_hide_tween.kill()
	_hide_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

## Where he is on the leap into the hiding spot (0..1): an arc that ends inside it, a little above the ground.
func _set_leap(t: float) -> void:
	_leap = t
	visual.position.x = _hide_offset.x * t
	visual.position.z = _hide_offset.z * t
	visual.scale = Vector3.ONE * lerpf(1.0, hide_scale, smoothstep(0.55, 1.0, t))
	body_visual.position.y = sin(t * PI) * hide_leap + t * 0.5

func _whoosh() -> void:
	if _audio and hop_sfx:
		_audio.play_sfx(hop_sfx, -4.0)

## Level won: stop dead where he is (path, drag target, speed and hop cleared) and ease into
## Idle (DraculaVisual's locomotion blend).
## He stays still until the scene is reloaded (Retry / Next build a fresh Dracula).
func halt() -> void:
	_points.clear()
	_hops.clear()
	_index = 0
	_speed = 0.0
	_cur_speed = 0.0
	velocity = Vector3.ZERO
	_ground_velocity = Vector3.ZERO
	_turning_in_place = false
	_drag_active = false
	_drag_clamped_at_edge = false
	if _state == State.ACTIVE:
		_state = State.IDLE   # _move() no longer steps a path
	body_visual.set_motion(0.0)
	burn_audio.stop()
	_haptic_timer = 0.0
	_exposure_rising = false
	rim_material.set_shader_parameter("intensity", 0.0)
	_set_flare(0.0)
	smoke.emitting = false
	embers.emitting = false
	var tw := create_tween().set_parallel()
	tw.tween_property(visual, "position:y", 0.0, 0.12)

func is_hidden() -> bool:
	return _hidden

## A villager's attack landed: he wraps himself in his cloak, spins and bursts into bats that fly
## past the camera, then death_finished("caught").
func play_caught_death() -> void:
	if not _begin_death():
		return
	smoke.emitting = false
	embers.emitting = false
	body_visual.pose_wrap(caught_spin_time * 0.5)
	var tw := create_tween()
	tw.tween_property(visual, "rotation:y", visual.rotation.y + TAU * caught_spin_turns, caught_spin_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(visual, "scale", Vector3(0.75, 1.08, 0.75), caught_spin_time).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam:
			bats.direction = (cam.global_position - bats.global_position).normalized() + Vector3.UP * 0.35
		bats.restart()
	)
	tw.tween_property(visual, "scale", Vector3(0.05, 0.6, 0.05), caught_vanish_time)
	tw.tween_callback(body_visual.mesh.hide)
	tw.tween_interval(caught_linger_time)
	tw.tween_callback(_finish_death.bind("caught"))

# ── Movement ──────────────────────────────────────────────────────────────

func _move(delta: float) -> void:
	velocity = Vector3.ZERO
	if _state != State.ACTIVE:
		_ground_velocity = Vector3.ZERO
		return
	_update_burn_pulses(delta)
	var prev_pos := global_position
	if _hold_left > 0.0:
		_hold_left -= delta
		_ground_velocity = Vector3.ZERO
		body_visual.set_motion(_hold_speed)
		return
	_step_path(delta)
	# Lock visual pitch and roll strictly to 0
	visual.rotation.x = 0.0
	visual.rotation.z = 0.0
	_ground_velocity = (global_position - prev_pos) / maxf(delta, 0.0001)
	# Animation: real ground speed (0 while turning in place → Idle; hops keep Run playing).
	var ground := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length() / maxf(delta, 0.0001)
	if is_moving() and _hops[_index] and _seg_travel > 0.0:
		ground = maxf(ground, run_speed)
	elif _turning_in_place and is_moving():
		ground = maxf(ground, pivot_step_speed)
	body_visual.set_motion(ground)
	_pass_the_time(delta)

## Left standing in the shade he turns to the camera and passes the time, then looks ahead again.
func _pass_the_time(delta: float) -> void:
	if is_moving() or _hidden or _exposure > 0.0:
		if _still > bored_after:
			body_visual.stop_clips()
		_still = 0.0
		_bored_end = INF
		return
	if _still == 0.0:
		_rest_heading = _heading
	_still += delta
	var cam := get_viewport().get_camera_3d()
	var face := _rest_heading
	if _still > bored_after and cam:
		var to_cam := cam.global_position - global_position
		var most := deg_to_rad(bored_turn)
		var turn := angle_difference(_rest_heading, atan2(-to_cam.x, -to_cam.z))
		face += clampf(turn if turn < most else -most, -most, most)   # his right side to us: that hand does it all
		if _bored_end == INF and absf(angle_difference(_heading, face)) < 0.2:
			_bored_end = _still + body_visual.play_bored(_bored_count)
			_bored_count += 1
	if _still > _bored_end:
		_still = 0.001   # not 0: he still knows where he looked
		_bored_end = INF
	if absf(angle_difference(_heading, face)) > 0.005:
		_turn_toward(face, delta, 7.0)

func _step_path(delta: float) -> void:
	if not is_moving():
		_turning_in_place = false
		visual.position.y = lerpf(visual.position.y, 0.0, minf(1.0, delta * 12.0))
		visual.rotation = Vector3(0.0, _heading, 0.0)
		return

	var hopping: bool = _hops[_index]
	if hopping:
		var to_land := _points[_index] - global_position
		_face_direction(delta, to_land, true)
		var runs := _seg_len > longest_hop
		var speed := run_speed * 1.1 if runs else _seg_len / maxf(hop_time, 0.05)
		_seg_travel = minf(_seg_travel + speed * delta, _seg_len)
		var t := _seg_travel / _seg_len if _seg_len > 0.0001 else 1.0
		var target := _points[_index]
		var flat := _seg_from.lerp(target, t)
		global_position = Vector3(flat.x, target.y, flat.z)
		visual.position.y = 0.0 if runs else sin(t * PI) * hop_height
		if runs:
			_cur_speed = run_speed
		if t >= 1.0:
			if not runs:
				_land_squash()
			_index += 1
			if is_moving():
				_begin_segment()
			else:
				_finish_path()
		return

	visual.position.y = 0.0
	var look_pos := _get_look_ahead_point(look_ahead_distance)
	var to_look := look_pos - global_position
	var flat_dist := Vector2(to_look.x, to_look.z).length()
	var steer_dir: Vector3
	if flat_dist > 0.001:
		steer_dir = Vector3(to_look.x, 0.0, to_look.z) / flat_dist
	else:
		var to_tgt := _points[_index] - global_position
		var td := Vector2(to_tgt.x, to_tgt.z).length()
		steer_dir = Vector3(to_tgt.x, 0.0, to_tgt.z) / maxf(td, 0.0001)

	if _face_direction(delta, steer_dir, false):
		_cur_speed = 0.0   # hold still for in-place turn
		return

	var rem := _remaining_distance()
	if rem < 0.04:
		_finish_path()
		return

	# Only apply arrival deceleration when finger is released or target is clamped at a shadow edge.
	# Mid-drag through open shade, Dracula keeps running at full cruising speed.
	var should_brake := (not _drag_active) or _drag_clamped_at_edge
	# Ease off into curves: full speed facing the path, corner_speed_share at 90° off it.
	var off := absf(angle_difference(_heading, atan2(-steer_dir.x, -steer_dir.z)))
	var cruise := minf(_speed, lerpf(run_speed, sun_speed, _lit)) * lerpf(corner_speed_share, 1.0, clampf(cos(off), 0.0, 1.0))
	var rate := acceleration if cruise > _cur_speed or _lit > 0.0 else slow_down_rate
	if should_brake:
		var brake := sqrt(2.0 * _brake_rate * rem)
		_cur_speed = minf(move_toward(_cur_speed, cruise, rate * delta), maxf(brake, 0.5))
	else:
		_cur_speed = move_toward(_cur_speed, cruise, rate * delta)

	var step := minf(_cur_speed * delta, rem)
	global_position += steer_dir * step
	global_position.y = _points[_index].y

	# Advance waypoint if reached or passed
	var to_wp := _points[_index] - global_position
	var wp_dist := Vector2(to_wp.x, to_wp.z).length()
	var advance := false
	if wp_dist < 0.25 and _index + 1 < _points.size():   # the last point is walked all the way (rem, above): no jump onto it
		advance = true
	elif _index + 1 < _points.size() and not _hops[_index + 1]:
		var next_seg := _points[_index + 1] - _points[_index]
		var from_wp := global_position - _points[_index]
		if Vector2(next_seg.x, next_seg.z).dot(Vector2(from_wp.x, from_wp.z)) > 0.0:
			advance = true

	if advance:
		_index += 1
		if is_moving():
			_begin_segment()
		else:
			_finish_path()

func _finish_path() -> void:
	if not _points.is_empty():
		var last := _points[-1]
		global_position = Vector3(last.x, last.y, last.z)
	_points.clear()
	_index = 0
	_cur_speed = 0.0
	_ground_velocity = Vector3.ZERO
	_turning_in_place = false
	arrived.emit()

func _face_direction(delta: float, dir: Vector3, mid_hop: bool) -> bool:
	var flat := Vector2(dir.x, dir.z)
	if flat.length_squared() < 0.0001:
		visual.rotation = Vector3(0.0, _heading, 0.0)
		return false
	var desired := atan2(-flat.x, -flat.y)
	var err := absf(angle_difference(_heading, desired))

	if not mid_hop and err > deg_to_rad(turn_in_place_angle):
		_turning_in_place = true
	if _turning_in_place and (mid_hop or err < deg_to_rad(turn_in_place_release)):
		_turning_in_place = false

	if not _turning_in_place and not mid_hop and _cur_speed < min_move_speed_for_facing and is_moving():
		_turn_vel = 0.0   # barely moving: hold his facing
	else:
		_turn_toward(desired, delta, pivot_response if _turning_in_place else turn_response)

	visual.rotation = Vector3(0.0, _heading, 0.0)
	return _turning_in_place

## Critically damped spring on the heading (no overshoot, no snap): it eases into and out of the
## turn, its rate capped at turn_speed_degrees. Stepped in substeps so a long frame stays stable.
func _turn_toward(desired: float, delta: float, w: float) -> void:
	var max_rate := deg_to_rad(turn_speed_degrees)
	var steps := maxi(1, ceili(delta * w / 0.25))
	var h := delta / steps
	for i in steps:
		var err := angle_difference(_heading, desired)
		_turn_vel += (w * w * err - 2.0 * w * _turn_vel) * h
		_turn_vel = clampf(_turn_vel, -max_rate, max_rate)
		_heading = wrapf(_heading + _turn_vel * h, -PI, PI)

## Move stick push (0..1, after the deadzone) → cruise speed (m/s): walking up to run_push,
## then evenly up to run_speed at a full push.
func speed_for_push(push: float, run_push: float) -> float:
	var p := clampf(push, 0.0, 1.0)
	if p <= run_push:
		return lerpf(stick_walk_speeds.x, stick_walk_speeds.y, p / maxf(run_push, 0.001))
	return lerpf(stick_walk_speeds.y, run_speed, (p - run_push) / maxf(1.0 - run_push, 0.001))

## Change the cruise speed of the current path (move stick: the push sets it every frame).
func set_cruise_speed(speed: float) -> void:
	_speed = maxf(speed, 0.0)

func _get_look_ahead_point(dist: float) -> Vector3:
	if not is_moving():
		return global_position
	if _hops[_index]:
		return _points[_index]
	var pos := global_position
	var target := _points[_index]
	var d := Vector2(target.x - pos.x, target.z - pos.z).length()
	if d >= dist or _index == _points.size() - 1:
		return pos.lerp(target, dist / maxf(d, 0.0001))
	var remaining := dist - d
	var from := target
	for i in range(_index + 1, _points.size()):
		if _hops[i]:
			return from
		var p := _points[i]
		var seg := Vector2(p.x - from.x, p.z - from.z).length()
		if seg >= remaining:
			return from.lerp(p, remaining / maxf(seg, 0.0001))
		remaining -= seg
		from = p
	return from

func _remaining_distance() -> float:
	if not is_moving():
		return 0.0
	var pos := global_position
	var d := Vector2(_points[_index].x - pos.x, _points[_index].z - pos.z).length()
	for i in range(_index + 1, _points.size()):
		d += _points[i - 1].distance_to(_points[i])
	return d

func _begin_segment() -> void:
	_seg_from = global_position
	_seg_len = _seg_from.distance_to(_points[_index])
	_seg_travel = 0.0
	if _hops[_index]:
		_whoosh()
		if _seg_len > longest_hop:
			body_visual.play_clip(&"Flinch")   # an arm before his face

func _update_burn_pulses(delta: float) -> void:
	if not _exposure_rising:
		_haptic_timer = 0.0
		return   # back in shade: a burn sound already playing finishes, none starts
	_haptic_timer -= delta
	# In sunlight: one copy of the burn sound at a time, always played to the end; if he is
	# still in the sun when it ends, it starts again from the top.
	if not burn_audio.playing and sizzle_sfx and (_audio == null or _audio.is_sfx_enabled()):
		burn_audio.play()
	if _haptic_timer <= 0.0:
		_haptic_timer = lerpf(burn_haptic_interval.x, burn_haptic_interval.y, _exposure / 100.0)
		if _haptics:
			_haptics.light()

func _kick_cue(build: Callable) -> void:
	if _cue_tween and _cue_tween.is_valid():
		_cue_tween.kill()
	_cue_tween = create_tween()
	build.call(_cue_tween)

func _finish_death(cause: String) -> void:
	_state = State.DEAD
	die()
	death_finished.emit(cause)
