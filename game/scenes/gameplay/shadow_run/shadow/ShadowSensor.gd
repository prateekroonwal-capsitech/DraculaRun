class_name ShadowSensor
extends Node3D

## ShadowSensor — gameplay truth for "is Dracula in shade?".
## Never reads the shadow map or rendered pixels. Each physics frame it casts one
## ray per sample point (feet, torso, head) toward the sun, masked to the
## `shadow_caster` physics layer. A blocked ray = that point is shaded.
##   exposure_fraction = lit_points / sample_points
## The exposure meter (0..100) rises at burn_rate * exposure_fraction per second, faster when he runs away from the shade (burn_metres),
## and recovers at heal_rate in full shade. At 100 `burned_out` fires once.
## Casters must therefore carry a simplified collision shape on the
## shadow_caster layer that matches their visible, shadow-casting mesh.

## Meaningful exposure change (≥ emit_step, or touching 0/100). Not every frame.
signal exposure_changed(value: float)
## Exposure reached 100. Fires once until reset().
signal burned_out

const CASTER_LAYER_BIT: int = 1 << 3   # project layer 4 "shadow_caster"

@export var ray_length: float = 60.0
@export_flags_3d_physics var caster_mask: int = CASTER_LAYER_BIT | (1 << 5)   # + layer 6 "moving_caster": villagers shade him too
## Exposure per second at full exposure. 100 / 1.2 → empty-to-dead in ~1.2 s (time to turn back).
@export var burn_rate: float = 100.0 / 1.2
## The farthest he gets from the shade in full sun (m), however fast he runs. The way back costs nothing extra. INF = only the time counts.
## From 2.8 on level 3 is won without turning the sun, from 3.4 on levels 2 and 5 too (RunThroughCheck tells).
@export var burn_metres: float = 2.6
## Recovery per second in full shade (slower than burning).
@export var heal_rate: float = 32.0
## Minimum change before exposure_changed is emitted.
@export var emit_step: float = 1.0

var exposure: float = 0.0
var exposure_fraction: float = 0.0
## True while Dracula is hidden in a HideSpot: the sun can't reach him (counts as full shade).
var shielded: bool = false

# Debug data for ShadowDebugOverlay (filled every sample; no allocations per frame).
var debug_from: PackedVector3Array = PackedVector3Array()
var debug_to: PackedVector3Array = PackedVector3Array()
var debug_lit: Array[bool] = []

var _points: Array[Node3D] = []
var _sun: SunRig
var _query: PhysicsRayQueryParameters3D
var _last_emitted: float = -100.0
var _burned: bool = false
var _was_at: Vector3 = Vector3.INF   # where he stood a step ago
var _edge: Vector3                    # where some of him was last in the shade
var _out: float = 0.0                 # the farthest he has been from there since (m)
var _ahead: float = 0.0               # how much more the metres have burned him than the seconds

func _ready() -> void:
	# Run after Dracula has moved and the sun has rotated this physics frame.
	process_physics_priority = 10
	_query = PhysicsRayQueryParameters3D.new()
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	set_physics_process(false)   # PDF §4: idle until the run starts

## Dependencies: the sample points on Dracula and the sun rig.
func setup(sample_points: Array[Node3D], sun_rig: SunRig) -> void:
	_points = sample_points
	_sun = sun_rig
	debug_from.resize(_points.size())
	debug_to.resize(_points.size())
	debug_lit.resize(_points.size())

func set_active(active: bool) -> void:
	set_physics_process(active)

func reset() -> void:
	exposure = 0.0
	exposure_fraction = 0.0
	_burned = false
	_last_emitted = -100.0
	_emit_if_meaningful(true)

## True when the segment from `point` toward the sun hits a shadow caster.
static func is_point_shaded(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D,
		point: Vector3, toward_sun: Vector3, length: float, mask: int) -> bool:
	query.from = point
	query.to = point + toward_sun * length
	query.collision_mask = mask
	return not space.intersect_ray(query).is_empty()

## Samples all points now and returns the lit fraction (0 = fully shaded).
func sample() -> float:
	if _sun == null or _points.is_empty():
		return 0.0
	if shielded:
		exposure_fraction = 0.0
		return 0.0
	var space := get_world_3d().direct_space_state
	var toward := _sun.get_toward_sun()
	var lit := 0
	for i in _points.size():
		var p := _points[i].global_position
		var shaded := is_point_shaded(space, _query, p, toward, ray_length, caster_mask)
		debug_from[i] = p
		debug_to[i] = p + toward * ray_length
		debug_lit[i] = not shaded
		if not shaded:
			lit += 1
	exposure_fraction = float(lit) / float(_points.size())
	return exposure_fraction

## Would all of him be in the shade if he stood at `at`? `him` = where he stands now.
func is_safe_at(at: Vector3, him: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	return _points.all(func(p: Node3D) -> bool:
		return is_point_shaded(space, _query, p.global_position - him + at, _sun.get_toward_sun(), ray_length, caster_mask))

## Advances the meter by delta seconds using the latest exposure_fraction.
func integrate(delta: float) -> void:
	var at := _points[0].global_position
	if exposure_fraction < 1.0 or at.distance_to(_was_at) > 0.5:   # farther than a step: put there, not walked
		_edge = at
		_out = 0.0
	_was_at = at
	if exposure_fraction > 0.0:
		var by_time := burn_rate * exposure_fraction * delta
		var out := maxf(_out, at.distance_to(_edge))
		var ahead := maxf(_ahead + 100.0 * (out - _out) / burn_metres - by_time, 0.0)   # on the way back the seconds catch up first
		exposure += by_time + ahead - _ahead
		_out = out
		_ahead = ahead
	else:
		exposure -= heal_rate * delta
		_ahead = 0.0
	exposure = clampf(exposure, 0.0, 100.0)
	_emit_if_meaningful(false)
	if exposure >= 100.0 and not _burned:
		_burned = true
		burned_out.emit()

func _physics_process(delta: float) -> void:
	sample()
	integrate(delta)

func _emit_if_meaningful(force: bool) -> void:
	var at_edge := (exposure <= 0.0 or exposure >= 100.0) and exposure != _last_emitted
	if force or at_edge or absf(exposure - _last_emitted) >= emit_step:
		_last_emitted = exposure
		exposure_changed.emit(exposure)
