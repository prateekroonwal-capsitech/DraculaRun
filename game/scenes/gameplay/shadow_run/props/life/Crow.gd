class_name Crow
extends Area3D

## A crow in the street: hops about, and flies off when Dracula comes near: low along the open street at first, then in a bend up
## over the roofs. It is gone only when it has left the picture. Placed along the way by tools/make_level.py.
## Only for the eye and the ear (RunFeedback plays its caw): guards do not notice.

signal flew

const FLY: Array[Texture2D] = [preload("res://game/assets/sprites/single/ui/globe/crow_0.png"), preload("res://game/assets/sprites/single/ui/globe/crow_1.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_2.png"), preload("res://game/assets/sprites/single/ui/globe/crow_3.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_4.png"), preload("res://game/assets/sprites/single/ui/globe/crow_5.png"),
	preload("res://game/assets/sprites/single/ui/globe/crow_6.png"), preload("res://game/assets/sprites/single/ui/globe/crow_7.png")]

const HOUSES := 8              # physics layer shadow_caster: walls, roofs, chimneys, trees
const CROUCH := 0.1            # s before it jumps up
const SPEED := Vector2(2.4, 9.0)   # m/s at the jump, and at full flight
const GATHER := 4.2            # m/s more each second
const BEATS := Vector2(5.2, 3.4)   # wing beats per second, likewise
const GLIDE_EVERY := 4         # beats, then it glides for one
const LEVEL_WINGS := 2         # the picture with its wings held out

@export var sprite: Sprite3D

var _hop: Tween
var _way: Curve3D              # its flight; none while it sits
var _time := 0.0
var _gone := 0.0               # m along _way
var _beat := 0.0
var _tilt := 0.0

func _ready() -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED   # _process turns it: a billboard cannot tilt
	body_entered.connect(_fly_up)
	_hop_about()

func _hop_about() -> void:
	if UiMotion.reduced:
		return
	_hop = create_tween()
	_hop.tween_interval(randf_range(1.2, 3.5))
	_hop.tween_callback(func() -> void: sprite.flip_h = randf() < 0.5)
	_hop.tween_property(sprite, "position:y", sprite.position.y + 0.12, 0.09).set_ease(Tween.EASE_OUT)
	_hop.tween_property(sprite, "position:y", sprite.position.y, 0.09).set_ease(Tween.EASE_IN)
	_hop.tween_callback(_hop_about)

func _fly_up(from: Node3D) -> void:
	if _way:
		return
	if _hop:
		_hop.kill()
	_way = way_out(sprite, from.global_position)
	sprite.flip_h = _way.get_point_position(2).x < _way.get_point_position(0).x
	flew.emit()

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if _way:
		_time += delta
	if _time < CROUCH:   # it sits, facing the camera, or crouches for the jump
		sprite.global_basis = camera.global_basis * Basis.from_scale(Vector3(1.0 + _time, 1.0 - 2.0 * _time, 1.0))
		return
	var power := clampf((_time - CROUCH) / 1.5, 0.0, 1.0)
	_gone += minf(SPEED.x + GATHER * (_time - CROUCH), SPEED.y) * delta
	var goes := (along(_way, _gone) - along(_way, _gone - 0.2)).normalized()
	# The wings beat hard at first; in full flight it glides every few beats.
	_beat += lerpf(BEATS.x, BEATS.y, power) * delta
	var glides := power >= 1.0 and int(_beat) % (GLIDE_EVERY + 1) == GLIDE_EVERY
	sprite.texture = FLY[LEVEL_WINGS if glides else int(_beat * FLY.size()) % FLY.size()]
	sprite.global_position = along(_way, _gone) + camera.global_basis.y * (0.0 if glides else 0.06 * sin(_beat * TAU))
	# It lies in the air the way it goes, seen from the camera: nose up while it climbs.
	var seen := camera.global_basis.inverse() * goes
	if absf(seen.x) > 0.25 * absf(seen.y):
		sprite.flip_h = seen.x < 0.0
	_tilt = lerpf(_tilt, clampf(atan2(seen.y, maxf(absf(seen.x), 0.01)) * 0.5, -0.25, 0.5), 1.0 - exp(-7.0 * delta))
	sprite.global_basis = camera.global_basis * Basis(Vector3.BACK, -_tilt if sprite.flip_h else _tilt)
	if has_left(sprite, goes):
		queue_free()

## Metres along a way; past its end straight on.
static func along(way: Curve3D, at: float) -> Vector3:
	at = maxf(at, 0.0)
	var past := at - way.get_baked_length()
	if past <= 0.0:
		return way.sample_baked(at, true)
	var last := way.point_count - 1
	return way.get_point_position(last) + way.get_point_out(last).normalized() * past

## A way into the sky that touches no house: away from `him` and across the picture if there is room, no steeper than it must be.
static func way_out(bird: Node3D, him: Vector3) -> Curve3D:
	var start := bird.global_position
	var away := Vector3(start.x - him.x, 0.0, start.z - him.z).normalized()
	var headings: Array[Vector3] = []
	for i in 12:
		headings.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0))
	var liking := func(h: Vector3) -> float: return 0.7 * h.dot(away) + 1.2 * absf(h.x) - 0.9 * maxf(h.z, 0.0)   # drawn from the side: across the picture, not at the camera
	headings.sort_custom(func(a: Vector3, b: Vector3) -> bool: return liking.call(a) > liking.call(b))
	var room := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	room.shape = ball
	room.collision_mask = HOUSES
	var way: Curve3D
	for lift: float in [1.0, 1.4, 2.0, 3.2, 5.0]:
		for h in headings:
			var side := Vector3(signf(h.x) if absf(h.x) > 0.1 else signf(away.x + 0.01), 0.0, -0.25)
			way = _bend([start, start + h * 1.6 + side * 0.4 + Vector3.UP * lift, start + h * 4.0 + side * 1.8 + Vector3.UP * 3.4 * lift,
				start + h * 6.0 + side * 6.0 + Vector3.UP * 5.6 * lift, start + h * 7.0 + side * 18.0 + Vector3.UP * 7.2 * lift])
			if _is_free(way, room, bird.get_world_3d().direct_space_state):
				return way
	return way

static func _is_free(way: Curve3D, room: PhysicsShapeQueryParameters3D, space: PhysicsDirectSpaceState3D) -> bool:
	var at := 0.9   # it may sit close to a wall
	while at < way.get_baked_length() + 10.0:   # by then it is out of the picture
		room.transform = Transform3D(Basis(), along(way, at))
		at += 1.5
		room.motion = along(way, at) - room.transform.origin
		if space.cast_motion(room)[0] < 1.0:
			return false
	return true

static func _bend(points: PackedVector3Array) -> Curve3D:
	var way := Curve3D.new()
	var last := points.size() - 1
	for i in last + 1:
		var out := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]) / 6.0
		way.add_point(points[i], -out, out)
	return way

## True once it has flown out of the picture, wings and all.
static func has_left(bird: Node3D, goes: Vector3) -> bool:
	var camera := bird.get_viewport().get_camera_3d()
	return camera == null or not (camera.is_position_in_frustum(bird.global_position) or camera.is_position_in_frustum(bird.global_position - goes))
