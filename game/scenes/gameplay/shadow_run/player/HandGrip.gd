class_name HandGrip
extends SkeletonModifier3D

## Keeps Dracula's hands on a thing that moves (the lock on the crypt door), over whatever clip he plays: each arm reaches from its
## shoulder to its point, the elbow stays on the side where the clip has it. Off = no cost.

const ARMS := [["UpperArm_L", "Forearm_L", "Hand_L"], ["UpperArm_R", "Forearm_R", "Hand_R"]]

var _points: Callable   # -> Array[Vector3], asked every frame: where his left and his right wrist go (world space)
var _fade: Tween

func _init() -> void:
	active = false

func hold(points: Callable, seconds: float) -> void:
	_points = points
	active = true
	_fade_to(1.0, seconds)

func let_go(seconds: float) -> void:
	if active:
		_fade_to(0.0, seconds)
		_fade.tween_callback(set_active.bind(false))

func _fade_to(to: float, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "influence", to, seconds).from(1.0 - to)

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	var points: Array[Vector3] = _points.call()
	for i in 2:
		var bones: Array = ARMS[i].map(sk.find_bone)
		var shoulder := sk.get_bone_global_pose(bones[0]).origin
		var elbow := sk.get_bone_global_pose(bones[1]).origin - shoulder
		var upper := elbow.length()
		var fore := sk.get_bone_global_pose(bones[1]).origin.distance_to(sk.get_bone_global_pose(bones[2]).origin)
		var to := sk.global_transform.affine_inverse() * points[i] - shoulder
		var far := clampf(to.length(), absf(upper - fore) + 0.01, (upper + fore) * 0.999)
		var way := to.normalized()
		var along := (upper * upper - fore * fore + far * far) / (2.0 * far)
		var bend := (elbow - way * elbow.dot(way)).normalized() * sqrt(maxf(upper * upper - along * along, 0.0))
		_point(sk, bones[0], bones[1], way * along + bend)
		_point(sk, bones[1], bones[2], way * (far - along) - bend)

## Turns a bone so that its child lies along `to` (skeleton space).
func _point(sk: Skeleton3D, bone: int, child: int, to: Vector3) -> void:
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion((sk.get_bone_global_pose(child).origin - pose.origin).normalized(), to.normalized())) * pose.basis
	sk.set_bone_global_pose(bone, pose)
