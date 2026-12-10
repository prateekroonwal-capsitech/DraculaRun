extends SceneTree

## Builds Dracula's "Bite" clip from his own skeleton and saves it as a static AnimationLibrary
## (dracula_extra_anims.tres, added to his AnimationPlayer by DraculaVisual._ready). Re-run after
## changing the rig or the poses below:
##   godot --headless --path . --script res://tools/dracula/make_bite_anim.gd
## Poses are written on top of the Idle clip's first frame, in model space (+X = his left,
## +Y = up, +Z = in front of him): "turn" bones get an extra rotation, "aim" bones point from
## their head to their child along a direction. Only spine, neck, head and arms are keyed: legs
## and cloak keep playing from the locomotion (the OneShot in DraculaVisual.tscn filters to these).

const OUT := "res://game/scenes/gameplay/shadow_run/player/Dracula/dracula_extra_anims.tres"
const BODY: Array[String] = ["Spine", "Chest", "Neck", "Head", "UpperArm_L", "Forearm_L", "Hand_L", "UpperArm_R", "Forearm_R", "Hand_R"]
const CHILD := {"UpperArm_L": "Forearm_L", "Forearm_L": "Hand_L", "UpperArm_R": "Forearm_R", "Forearm_R": "Hand_R"}

func _init() -> void:
	var v: DraculaVisual = load("res://game/scenes/gameplay/shadow_run/player/DraculaVisual.tscn").instantiate()
	root.add_child(v)
	v.animation_tree.active = false
	var sk := v.skeleton
	var ap: AnimationPlayer = v.animation_tree.get_node(v.animation_tree.anim_player)
	var idle := ap.get_animation(&"Idle")
	var skel_path := String(ap.get_node(ap.root_node).get_path_to(sk))
	# The Idle pose at its first frame.
	var idle_rot := {}
	for t in idle.get_track_count():
		if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			idle_rot[String(idle.track_get_path(t).get_concatenated_subnames())] = idle.rotation_track_interpolate(t, 0.0)

	# Keys: time → pose. Angles in radians; aims in model space.
	var keys := [
		[0.0, {}],
		# Rears up, head back, claws raised in front (never out to the sides: the cloak hangs there).
		[0.16, {"Spine": _t(-0.08), "Chest": _t(-0.08), "Neck": _t(-0.1), "Head": _t(-0.3),
			"UpperArm": [0.45, 0.15, 0.55], "Forearm": [0.1, 0.8, 0.4]}],
		# Lunges onto the neck: bent forward, head tilted to bite, hands grip the shoulders.
		[0.32, {"Spine": _t(0.22), "Chest": _t(0.18), "Neck": _t(0.14), "Head": _t(0.32, -0.32),
			"UpperArm": [0.16, -0.3, 0.3], "Forearm": [-0.12, 0.2, 0.32]}],
		# Two pulls (drinking).
		[0.5, {"Spine": _t(0.24), "Chest": _t(0.24), "Neck": _t(0.18), "Head": _t(0.42, -0.36),
			"UpperArm": [0.16, -0.36, 0.26], "Forearm": [-0.14, 0.14, 0.34]}],
		[0.66, {"Spine": _t(0.22), "Chest": _t(0.18), "Neck": _t(0.14), "Head": _t(0.32, -0.32),
			"UpperArm": [0.16, -0.3, 0.3], "Forearm": [-0.12, 0.2, 0.32]}],
		[0.82, {"Spine": _t(0.24), "Chest": _t(0.24), "Neck": _t(0.18), "Head": _t(0.42, -0.36),
			"UpperArm": [0.16, -0.36, 0.26], "Forearm": [-0.14, 0.14, 0.34]}],
		# Lets go and straightens, head up.
		[1.05, {"Spine": _t(0.06), "Chest": _t(0.02), "Head": _t(-0.12),
			"UpperArm": [0.2, -0.9, 0.2], "Forearm": [0.0, -0.6, 0.6]}],
		[1.3, {}],
	]
	var anim := Animation.new()
	anim.length = 1.3
	var track := {}
	for b in BODY:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("%s:%s" % [skel_path, b]))
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		track[b] = t
	for k in keys:
		var pose := _solve(sk, idle_rot, k[1])
		for b in BODY:
			anim.rotation_track_insert_key(track[b], k[0], pose[b])
	var lib := AnimationLibrary.new()
	lib.add_animation(&"Bite", anim)
	var err := ResourceSaver.save(lib, OUT)
	print("make_bite_anim: saved %s (%s), %d keys" % [OUT, error_string(err), keys.size()])
	quit(0 if err == OK else 1)

## A model-space turn: pitch (+ leans forward / head down), then roll about +Z (- tilts to his left).
static func _t(pitch: float, roll: float = 0.0) -> Basis:
	return Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)

## Local rotations of BODY for `spec`, built from the Idle pose in hierarchy order.
static func _solve(sk: Skeleton3D, idle_rot: Dictionary, spec: Dictionary) -> Dictionary:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if idle_rot.has(n):
			sk.set_bone_pose_rotation(i, idle_rot[n])
	var out := {}
	for b in BODY:
		var i := sk.find_bone(b)
		sk.force_update_all_bone_transforms()
		var g := sk.get_bone_global_pose(i)
		var pg := sk.get_bone_global_pose(sk.get_bone_parent(i))
		var key := b.trim_suffix("_L").trim_suffix("_R")
		var desired := g.basis
		if spec.has(b) and spec[b] is Basis:
			desired = (spec[b] as Basis) * g.basis
		elif spec.has(key) and spec[key] is Array:
			var s := 1.0 if b.ends_with("_L") else -1.0
			var a: Array = spec[key]
			var dir := Vector3(a[0] * s, a[1], a[2]).normalized()
			var now := (sk.get_bone_global_pose(sk.find_bone(CHILD[b])).origin - g.origin).normalized()
			desired = Basis(Quaternion(now, dir)) * g.basis
		var local := (pg.basis.orthonormalized().inverse() * desired.orthonormalized()).get_rotation_quaternion()
		sk.set_bone_pose_rotation(i, local)
		out[b] = local
	return out
