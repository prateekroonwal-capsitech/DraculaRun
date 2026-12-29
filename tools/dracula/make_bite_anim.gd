extends SceneTree

## Builds Dracula's extra clips from his own skeleton and saves them as a static AnimationLibrary
## (dracula_extra_anims.tres, added to his AnimationPlayer by DraculaVisual._ready): Bite, OpenDoor and
## TryDoor (the crypt), Flinch (the sun in front of him), Hide and Unhide, and what he does left standing: Nails, Swirl, Yawn. Re-run after changing the rig or the poses below:
##   godot --headless --path . --script res://tools/dracula/make_bite_anim.gd
## Poses are written on top of the Idle clip's first frame, in model space (+X = his left,
## +Y = up, +Z = in front of him): "turn" bones get an extra rotation, "aim" bones point from
## their head to their child along a direction. Bite and the two door clips key only spine, neck, head and arms:
## legs and cloak keep playing from the locomotion (the Bite OneShot in DraculaVisual.tscn filters to these).
## Hide, Unhide and Swirl key all of him (the Act OneShot).

const OUT := "res://game/scenes/gameplay/shadow_run/player/Dracula/dracula_extra_anims.tres"
const BODY: Array[String] = ["Spine", "Chest", "Neck", "Head", "UpperArm_L", "Forearm_L", "Hand_L", "UpperArm_R", "Forearm_R", "Hand_R"]
const CHILD := {"UpperArm_L": "Forearm_L", "Forearm_L": "Hand_L", "UpperArm_R": "Forearm_R", "Forearm_R": "Hand_R",
	"Thigh_L": "Shin_L", "Shin_L": "Foot_L", "Thigh_R": "Shin_R", "Shin_R": "Foot_R"}
## How far to his left each column of cloak bones hangs.
const CAPE := {"C": 0.0, "ML": 0.5, "L": 1.0, "MR": -0.5, "R": -1.0}

var _sk: Skeleton3D
var _skel_path: String
var _idle_rot := {}                # bone -> local rotation in Idle's first frame
var _idle_basis := {}              # bone -> the same in model space
var _all: Array[String] = []       # every bone Idle turns, parents first

func _init() -> void:
	var v: DraculaVisual = load("res://game/scenes/gameplay/shadow_run/player/DraculaVisual.tscn").instantiate()
	root.add_child(v)
	v.animation_tree.active = false
	_sk = v.skeleton
	var ap: AnimationPlayer = v.animation_tree.get_node(v.animation_tree.anim_player)
	var idle := ap.get_animation(&"Idle")
	_skel_path = String(ap.get_node(ap.root_node).get_path_to(_sk))
	# The Idle pose at its first frame.
	for t in idle.get_track_count():
		if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_idle_rot[String(idle.track_get_path(t).get_concatenated_subnames())] = idle.rotation_track_interpolate(t, 0.0)
	_to_idle()
	for i in _sk.get_bone_count():
		_idle_basis[_sk.get_bone_name(i)] = _sk.get_bone_global_pose(i).basis
		if _idle_rot.has(_sk.get_bone_name(i)):
			_all.append(_sk.get_bone_name(i))

	var lib := AnimationLibrary.new()
	lib.add_animation(&"Bite", _clip(_bite(), BODY))
	lib.add_animation(&"OpenDoor", _clip(_open_door(), BODY))
	lib.add_animation(&"TryDoor", _clip(_try_door(), BODY))
	lib.add_animation(&"TurnKey", _clip(_turn_key(), BODY))
	lib.add_animation(&"Flinch", _clip(_flinch(), BODY))
	lib.add_animation(&"Hide", _clip(_hide(), _all))
	lib.add_animation(&"Unhide", _clip(_unhide(), _all))
	lib.add_animation(&"Nails", _clip(_nails(), BODY))
	lib.add_animation(&"Swirl", _clip(_swirl(), _all))
	lib.add_animation(&"Yawn", _clip(_yawn(), BODY))
	var err := ResourceSaver.save(lib, OUT)
	print("make_bite_anim: saved %s (%s): %s" % [OUT, error_string(err), ", ".join(lib.get_animation_list())])
	quit(0 if err == OK else 1)

# ── The poses. Keys: time → pose. Angles in radians; aims in model space. ──────────

func _bite() -> Array:
	return [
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

## Both hands on the two leaves, a push with his whole weight, arms follow the leaves apart. The leaves give at 0.3 s.
func _open_door() -> Array:
	return [
		[0.0, {}],
		[0.18, {"Spine": _t(-0.1), "Chest": _t(-0.06), "Head": _t(-0.05), "UpperArm": [0.45, -0.35, 0.5], "Forearm": [0.0, 0.75, 0.55]}],
		[0.34, {"Spine": _t(0.26), "Chest": _t(0.14), "Head": _t(-0.25), "UpperArm": [0.22, 0.0, 1.0], "Forearm": [0.08, 0.15, 1.0]}],
		[0.62, {"Spine": _t(0.12), "Chest": _t(0.06), "Head": _t(-0.12), "UpperArm": [0.75, -0.05, 0.7], "Forearm": [0.7, 0.1, 0.75]}],
		[1.0, {}],
	]

## Takes the rings, leans back and pulls twice (0.28 and 0.52 s), lets go, shrugs and shakes his head.
func _try_door() -> Array:
	var grab := {"Spine": _t(0.26), "Chest": _t(0.16), "Head": _t(-0.1), "UpperArm": [0.12, -0.75, 0.6], "Forearm": [-0.08, -0.1, 1.0]}
	var pull := {"Spine": _t(0.12), "Chest": _t(0.06), "Head": _t(-0.2), "UpperArm": [0.1, -0.6, 0.9], "Forearm": [-0.06, -0.5, 1.0]}
	var hang := {"Spine": _t(0.02), "Chest": _t(0.0), "Head": _t(-0.45), "UpperArm": [0.08, -0.62, 1.0], "Forearm": [-0.05, -0.6, 1.0]}
	var slip := {"Spine": _t(-0.2), "Chest": _t(-0.1), "Head": _t(-0.25), "UpperArm": [0.45, 0.35, 0.75], "Forearm": [0.3, 0.9, 0.35]}
	var shrug := {"UpperArm": [0.6, -0.8, 0.2], "Forearm": [0.95, 0.3, 0.45], "Spine": _t(-0.04)}
	return [
		[0.0, {}],
		[0.12, grab],
		[0.23, pull], [0.34, grab],
		[0.45, pull], [0.56, grab],
		[0.67, hang], [1.01, hang],
		[1.13, slip],
		[1.42, shrug],
		[1.56, shrug.merged({"Head": _t(0.08, 0.1, 0.55)})],
		[1.74, shrug.merged({"Head": _t(0.08, -0.1, -0.55)})],
		[1.92, shrug.merged({"Head": _t(0.08, 0.1, 0.45)})],
		[2.08, shrug.merged({"Head": _t(0.1)})],
		[2.4, {}],
	]

## The right key: he bends to the lock, puts it in, turns it with his whole shoulder, and straightens up as the lock falls.
func _turn_key() -> Array:
	var bend := {"Spine": _t(0.26), "Chest": _t(0.16), "Head": _t(0.1), "UpperArm": [0.12, -0.75, 0.6], "Forearm": [-0.08, -0.1, 1.0]}
	var turn := {"Spine": _t(0.36), "Chest": _t(0.24), "Head": _t(0.16), "UpperArm": [0.12, -0.8, 0.55], "Forearm": [-0.08, -0.2, 1.0]}
	return [[0.0, {}], [0.12, bend], [0.2, bend], [0.46, turn], [0.6, bend], [0.85, {}]]

## The sun right in front of him: an arm before his face, head turned away, he leans back from it, then peeps over the arm.
func _flinch() -> Array:
	var arm := {"UpperArm_R": [-0.3, 0.35, 0.85], "Forearm_R": [0.8, 0.5, 0.3], "UpperArm_L": [0.5, -0.7, -0.35], "Forearm_L": [0.5, -0.2, 0.7]}
	return [
		[0.0, {}],
		[0.1, arm.merged({"Spine": _t(-0.24), "Chest": _t(-0.16), "Neck": _t(0.05), "Head": _t(0.12, 0.0, -0.55)})],
		[0.34, arm.merged({"Spine": _t(-0.2), "Chest": _t(-0.13), "Neck": _t(0.05), "Head": _t(0.08, 0.0, -0.45)})],
		[0.5, arm.merged({"Spine": _t(-0.12), "Chest": _t(-0.08), "Head": _t(-0.06, 0.12, 0.0)})],
		[0.75, {}],
	]

## Ducks, leaps with his cloak flying behind him, curls up and dives in.
func _hide() -> Array:
	return [
		[0.0, {}],
		[0.1, {"drop": 0.2, "Thigh": [0.12, -0.75, 0.66], "Shin": [0.0, -0.8, -0.6], "Foot": _t(0.0), "Spine": _t(0.4), "Head": _t(-0.3),
			"UpperArm": [0.35, -0.5, -0.7], "Forearm": [0.2, -0.6, -0.5], "Cape": [0.3, -1.0, -0.35]}],
		[0.24, {"Thigh_L": [0.1, -0.15, 1.0], "Thigh_R": [-0.1, -0.7, 0.7], "Shin": [0.0, -0.8, -0.6], "Foot": _t(0.6), "Spine": _t(0.2), "Head": _t(-0.3),
			"UpperArm": [0.25, 0.75, 0.6], "Forearm": [0.0, 0.8, 0.6], "Cape": [0.6, -0.9, -0.3]}],
		[0.42, _curled()],
	]

## Bursts out of the hiding place, arms and cloak thrown open like wings, lands and stands proud.
func _unhide() -> Array:
	var wings := {"UpperArm": [1.0, 0.25, 0.1], "Forearm": [0.8, 0.65, 0.15], "Cape": [1.0, -0.35, -0.15]}
	return [
		[0.0, _curled()],
		[0.14, {"Thigh_L": [0.1, -0.5, 0.85], "Thigh_R": [-0.1, -0.9, 0.35], "Shin": [0.0, -0.8, -0.6], "Foot": _t(0.6), "Spine": _t(-0.1), "Head": _t(-0.2),
			"UpperArm": [0.6, 0.8, 0.1], "Forearm": [0.35, 0.95, 0.1], "Cape": [0.7, -0.6, -0.4]}],
		[0.3, {"drop": 0.16, "Thigh": [0.16, -0.8, 0.58], "Shin": [0.0, -0.85, -0.52], "Foot": _t(0.0), "Spine": _t(0.16), "Head": _t(-0.15)}.merged(wings)],
		[0.48, {"Spine": _t(-0.12), "Chest": _t(-0.06), "Head": _t(-0.12)}.merged(wings)],
		[0.68, {"Spine": _t(-0.1), "Chest": _t(-0.05), "Head": _t(-0.1)}.merged(wings)],
		[1.0, {}],
	]

## Looks at his nails, polishes them on his chest, holds them away from him and admires them.
func _nails() -> Array:
	var hip := {"UpperArm_L": [0.75, -0.65, -0.15], "Forearm_L": [-0.55, -0.45, 0.6]}
	var look := hip.merged({"UpperArm_R": [-0.35, -0.45, 0.8], "Forearm_R": [0.2, 0.9, 0.3], "Spine": _t(-0.05), "Head": _t(0.22, 0.15, -0.3)})
	var up := hip.merged({"UpperArm_R": [-0.35, -0.38, 0.6], "Forearm_R": [0.85, 0.5, 0.35], "Head": _t(0.1, 0.0, 0.15)})
	var down := hip.merged({"UpperArm_R": [-0.4, -0.55, 0.55], "Forearm_R": [0.85, 0.2, 0.42], "Head": _t(0.1, 0.0, 0.15)})
	var admire := hip.merged({"UpperArm_R": [-0.4, 0.0, 0.95], "Forearm_R": [-0.05, 0.85, 0.5], "Spine": _t(-0.12), "Head": _t(-0.05, 0.28, -0.3)})
	return [
		[0.0, {}],
		[0.35, look],
		[0.75, look.merged({"Hand_R": _t(0.0, 0.0, 0.9)})],
		[1.1, look],
		[1.35, up], [1.48, down], [1.61, up], [1.74, down], [1.87, up],
		[2.25, admire],
		[2.85, admire.merged({"Hand_R": _t(0.0, 0.0, 0.7)})],
		[3.3, {}],
	]

## Swings his cloak wide open, lets it fall and looks over one shoulder and the other.
func _swirl() -> Array:
	var open := {"UpperArm": [1.0, 0.1, 0.1], "Forearm": [0.9, 0.35, 0.2], "Cape": [1.0, -0.6, -0.05, -0.3], "Spine": _t(-0.14), "Head": _t(-0.15)}
	return [
		[0.0, {}],
		[0.3, open],
		[0.55, open],
		[1.0, {"Head": _t(0.02, 0.0, 0.5)}],
		[1.4, {"Head": _t(0.02, 0.0, 0.5)}],
		[1.65, {"Head": _t(0.02, 0.0, -0.5)}],
		[2.05, {"Head": _t(0.02, 0.0, -0.5)}],
		[2.4, {}],
	]

## A big yawn: stretches one arm, pats his mouth with the other hand, then his head drops and he shakes himself awake.
func _yawn() -> Array:
	var stretch := {"UpperArm_L": [0.65, 0.75, 0.05], "Forearm_L": [0.2, 0.97, -0.1], "Spine": _t(-0.12), "Chest": _t(-0.14), "Head": _t(-0.42, 0.1)}
	var near := stretch.merged({"UpperArm_R": [-0.4, -0.05, 0.85], "Forearm_R": [0.55, 0.8, 0.0]})
	var off := stretch.merged({"UpperArm_R": [-0.4, -0.1, 0.9], "Forearm_R": [0.45, 0.75, 0.4]})
	var tired := {"Spine": _t(0.04), "Chest": _t(0.05), "Neck": _t(0.1)}
	return [
		[0.0, {}],
		[0.45, near],
		[0.62, off], [0.78, near], [0.94, off], [1.1, near], [1.26, off], [1.42, near],
		[1.85, tired.merged({"Head": _t(0.45)})],
		[2.3, tired.merged({"Head": _t(0.5)})],
		[2.45, {"Head": _t(0.1, 0.0, 0.45)}],
		[2.6, {"Head": _t(0.05, 0.0, -0.45)}],
		[2.75, {"Head": _t(0.0, 0.0, 0.25)}],
		[3.0, {}],
	]

func _curled() -> Dictionary:
	return {"Thigh": [0.1, 0.1, 1.0], "Shin": [0.0, -0.9, -0.4], "Foot": _t(0.4), "Spine": _t(0.45), "Chest": _t(0.35), "Head": _t(0.4),
		"UpperArm": [0.1, -0.5, 0.8], "Forearm": [-0.7, 0.1, 0.6], "Cape": [0.4, -0.8, -0.4]}

# ── Making a clip ──────────────────────────────

func _clip(keys: Array, bones: Array[String]) -> Animation:
	var anim := Animation.new()
	anim.length = keys[-1][0]
	var track := {}
	for b in bones:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("%s:%s" % [_skel_path, b]))
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		track[b] = t
	var hips := -1
	if bones == _all:
		hips = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips, NodePath("%s:Hips" % _skel_path))
	for k: Array in keys:
		var pose := _solve(k[1], bones)
		for b in bones:
			anim.rotation_track_insert_key(track[b], k[0], pose[b])
		if hips >= 0:
			anim.position_track_insert_key(hips, k[0], _sk.get_bone_pose_position(_sk.find_bone("Hips")) + Vector3.DOWN * float(k[1].get("drop", 0.0)))
	return anim

## A model-space turn: pitch (+ leans forward / head down), then roll about +Z (- tilts to his left), then yaw (+ looks to his left).
static func _t(pitch: float, roll: float = 0.0, yaw: float = 0.0) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)

func _to_idle() -> void:
	for n: String in _idle_rot:
		_sk.set_bone_pose_rotation(_sk.find_bone(n), _idle_rot[n])
	_sk.force_update_all_bone_transforms()

## Local rotations of `bones` for `spec`, built from the Idle pose in hierarchy order. A name without _L / _R means both
## sides, mirrored. "Foot" is a turn from flat on the ground, "Cape" [outwards, up, forwards] aims the whole cloak; a fourth number
## is how far forwards its middle goes when that is not the same (the sides come round him).
func _solve(spec: Dictionary, bones: Array[String]) -> Dictionary:
	_to_idle()
	var out := {}
	for b in bones:
		var i := _sk.find_bone(b)
		_sk.force_update_all_bone_transforms()
		var g := _sk.get_bone_global_pose(i)
		var pg := _sk.get_bone_global_pose(_sk.get_bone_parent(i))
		var key := b.trim_suffix("_L").trim_suffix("_R")
		var desired := g.basis
		var want: Variant = spec.get(b, spec.get(key))
		var side := 1.0 if spec.has(b) or b.ends_with("_L") else -1.0
		var tip: String = CHILD.get(b, "")
		if b.begins_with("Cape_") and spec.has("Cape") and not b.ends_with("4"):
			want = spec["Cape"]
			side = CAPE[b.substr(5, b.length() - 6)]
			tip = b.left(-1) + str(int(b.right(1)) + 1)
			if (want as Array).size() > 3:
				want = [want[0], want[1], lerpf(want[3], want[2], absf(side))]
		if key == "Foot" and want is Basis:
			desired = (want as Basis) * (_idle_basis[b] as Basis)
		elif want is Basis:
			desired = (want as Basis) * g.basis
		elif want is Array:
			var dir := Vector3(want[0] * side, want[1], want[2]).normalized()
			var now := (_sk.get_bone_global_pose(_sk.find_bone(tip)).origin - g.origin).normalized()
			desired = Basis(Quaternion(now, dir)) * g.basis
		var local := (pg.basis.orthonormalized().inverse() * desired.orthonormalized()).get_rotation_quaternion()
		_sk.set_bone_pose_rotation(i, local)
		out[b] = local
	return out
