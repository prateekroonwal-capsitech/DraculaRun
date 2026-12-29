class_name DraculaVisual
extends Node3D

## DraculaVisual — the imported, animated Dracula (inherited scene of Dracula/dracula.glb).
## DraculaController owns position, heading (turning), hops, burn and death; every
## physics frame it calls set_motion() with his real ground speed, and this drives the
## AnimationTree in DraculaVisual.tscn:
##   * Locomotion (BlendSpace1D, x = speed m/s): Idle 0, Walk at walk_clip_speed,
##     Run at run_clip_speed. The gait is chosen by speed, not by the raw position: Idle→Walk
##     below walk_clip_speed, pure Walk up to gait_walk_max (a light stick push), a smooth
##     Walk→Run crossfade up to gait_run_min, then pure Run;
##   * Speed (TimeScale): above the Walk point playback is scaled by
##     speed / (blended clip speed), so the feet don't slide (capped at max_time_scale).
## Only Idle / Walk / Run are imported (dracula_import.gd drops the unused clips).
## Cloak motion is baked into the clips (no runtime cloak script). Hops keep Run playing
## (the controller passes run speed while hopping). Speed changes are smoothed with
## locomotion_blend_time, so stopping eases into Idle.

@export var animation_tree: AnimationTree
@export var skeleton: Skeleton3D
@export var mesh: MeshInstance3D

var grip := HandGrip.new()
## Dissolving material for the sunlight death (dracula_ash.gdshader).
@export var ash_material: ShaderMaterial
## Ground speed each clip was authored for (m/s), measured from the planted foot:
## Walk 1.44, Run 4.24.
@export var walk_clip_speed: float = 1.44
@export var run_clip_speed: float = 4.24
## Crossfade time, seconds (exponential smoothing time constant). Short: the controller already
## eases his speed, so a long one only makes the legs lag the body (Run playing while he slows).
@export var locomotion_blend_time: float = 0.08
## Never play slower than this when moving above walk speed (keeps the stride lively).
@export var min_time_scale: float = 0.5
## Never play faster than this (a frantic stride reads worse than a little foot slide).
@export var max_time_scale: float = 1.75   # Run plays x1.70 at the 7.2 m/s run
## Pure Walk up to this speed (m/s), pure Run from gait_run_min; crossfade between.
@export var gait_walk_max: float = 2.0
@export var gait_run_min: float = 3.8
## Speed threshold for Run animation (m/s). Below this, hysteresis timer checks before dropping to Walk/Idle.
@export var run_threshold_speed: float = 2.0
## Hysteresis delay (seconds): speed must stay below run_threshold_speed for this long before dropping from Run to Walk/Idle.
@export var run_drop_delay: float = 0.2

const _P_LOCO := &"parameters/Locomotion/blend_position"
const _P_BITE := &"parameters/Bite/request"
const _P_ACT := &"parameters/Act/request"
## Clips beyond the .glb's Idle / Walk / Run, made by tools/dracula/make_bite_anim.gd ("dracula/Bite" ...).
const _EXTRA_ANIMS := preload("res://game/scenes/gameplay/shadow_run/player/Dracula/dracula_extra_anims.tres")
const _P_SPEED := &"parameters/Speed/scale"
## Mesh surfaces that do not burn to ash: cloak and lining.
const _CLOAK_SURFACES: Array[int] = [5, 6]

var _target_speed: float = 0.0
var _speed: float = 0.0
var _below_run_timer: float = 0.0
var _was_running: bool = false
var _acting: bool = false   # a whole-body clip plays (play_act)
var _ash: Array[ShaderMaterial] = []
var _worn := {}   # surface -> the material he wears there, kept while it is ash

func _ready() -> void:
	var player := animation_tree.get_node(animation_tree.anim_player) as AnimationPlayer
	if not player.has_animation_library(&"dracula"):
		player.add_animation_library(&"dracula", _EXTRA_ANIMS)
	animation_tree.active = true
	skeleton.add_child(grip)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # a vampire has no shadow
	_apply()
	set_process(false)   # PDF §4: tick only while blends are changing

## He comes in the cape chosen in the wardrobe.
func inject_services(registry: Node) -> void:
	if registry:
		wear(Wardrobe.worn(registry.get_service(&"save") as SaveManager))

## `cape`: one of Wardrobe.CAPES. The same shaders in other colours, so a level compiles nothing new.
func wear(cape: Dictionary) -> void:
	mesh.set_surface_override_material(_CLOAK_SURFACES[0], cape.cloak)
	mesh.set_surface_override_material(_CLOAK_SURFACES[1], cape.lining)

## Called by DraculaController every physics frame: real ground speed (m/s).
func set_motion(speed: float) -> void:
	_target_speed = maxf(0.0, speed)
	if _acting and speed > gait_walk_max:   # he runs off: the legs run again
		_acting = false
		animation_tree.set(_P_ACT, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	if not is_processing() and (not is_equal_approx(_target_speed, _speed) or _was_running):
		set_process(true)

## Snap straight to Idle (level start, death).
func reset_to_idle() -> void:
	_target_speed = 0.0
	_speed = 0.0
	_was_running = false
	_below_run_timer = run_drop_delay
	_apply()

func _process(delta: float) -> void:
	# Animation hysteresis: don't drop from Run to Walk/Idle during short speed dips
	if _target_speed >= run_threshold_speed:
		_was_running = true
		_below_run_timer = 0.0
	elif _was_running:
		_below_run_timer += delta
		if _below_run_timer >= run_drop_delay:
			_was_running = false

	var effective_target := _target_speed
	if _was_running and effective_target < run_threshold_speed:
		effective_target = run_threshold_speed

	_speed = lerpf(_speed, effective_target, 1.0 - exp(-delta / maxf(0.01, locomotion_blend_time)))
	if absf(_speed - _target_speed) < 0.01 and not _was_running:
		_speed = _target_speed
		set_process(false)
	_apply()

func _apply() -> void:
	var run_w := smoothstep(gait_walk_max, gait_run_min, _speed)   # 0 = walk, 1 = run
	var pos := _speed if _speed <= walk_clip_speed else lerpf(walk_clip_speed, run_clip_speed, run_w)
	animation_tree.set(_P_LOCO, pos)
	var time_scale := 1.0
	if _speed > walk_clip_speed:
		time_scale = clampf(_speed / lerpf(walk_clip_speed, run_clip_speed, run_w), min_time_scale, max_time_scale)
	animation_tree.set(_P_SPEED, time_scale)

## Where he is in his stride: the left foot comes down at 0, the right one at 0.5. Below 0 = he stands.
func stride() -> float:
	if _speed < 0.4:
		return -1.0
	var clip := "parameters/Locomotion/%d/" % (2 if _speed > (gait_walk_max + gait_run_min) * 0.5 else 1)
	return fposmod(animation_tree.get(clip + "current_position") / maxf(animation_tree.get(clip + "current_length"), 0.01), 1.0)

## The bite (1.3 s clip, played x1.6 = 0.8 s): rears up, lunges onto the neck, drinks, lets go.
func play_bite() -> void:
	play_clip(&"Bite", 1.6)

## A clip on his upper body (Bite, OpenDoor, TryDoor, Flinch): the OneShot fades in and out over the locomotion; legs and cloak
## keep playing.
func play_clip(clip: StringName, speed: float = 1.0) -> void:
	_use_clip(&"BiteClip", clip)
	animation_tree.set(&"parameters/BiteSpeed/scale", speed)
	animation_tree.set(_P_BITE, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

## A clip on all of him (Hide, Unhide).
func play_act(clip: StringName) -> void:
	_use_clip(&"ActClip", clip)
	_acting = true
	animation_tree.set(_P_ACT, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

## Breaks off a clip (he was only passing the time and is needed again).
func stop_clips() -> void:
	_acting = false
	for request in [_P_BITE, _P_ACT]:
		animation_tree.set(request, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

## Left standing: his nails, his cloak, a yawn (`number` counts on). Returns how long it takes (s).
func play_bored(number: int) -> float:
	var clip: StringName = [&"Nails", &"Swirl", &"Yawn"][number % 3]
	if clip == &"Swirl":
		play_act(clip)
	else:
		play_clip(clip)
	return _EXTRA_ANIMS.get_animation(clip).length

func _use_clip(node: StringName, clip: StringName) -> void:
	var tree := animation_tree.tree_root as AnimationNodeBlendTree
	(tree.get_node(node) as AnimationNodeAnimation).animation = StringName("dracula/" + clip)

# ── Death poses ───────────────────────────────────────────────────────────

## Throw both arms up against the sun, head turned down.
func pose_shield(time: float) -> void:
	var to := {}
	for side: String in ["R", "L"]:
		var s := -1.0 if side == "R" else 1.0   # model space: +X = his left, +Z = in front of him
		var high := 0.25 if side == "R" else 0.0
		to["UpperArm_" + side] = _aimed("UpperArm_" + side, "Forearm_" + side, Vector3(s * 0.45, 0.25 + high, 0.8))
		to["Forearm_" + side] = _aimed("Forearm_" + side, "Hand_" + side, Vector3(-s * 0.55, 0.8, 0.3))
	to["Head"] = _turned("Head", Vector3.RIGHT, 0.45)
	to["Spine"] = _turned("Spine", Vector3.RIGHT, -0.22)
	_pose(to, {}, time)

## Wrap the cloak around him, arms crossed on his chest.
func pose_wrap(time: float) -> void:
	var to := {}
	var at := {}
	for side: String in ["R", "L"]:
		var s := -1.0 if side == "R" else 1.0
		to["UpperArm_" + side] = _aimed("UpperArm_" + side, "Forearm_" + side, Vector3(s * 0.15, -0.8, 0.55))
		to["Forearm_" + side] = _aimed("Forearm_" + side, "Hand_" + side, Vector3(-s * 0.9, 0.35, 0.35))
		# The side columns of cloth come round to the front.
		to["Cape_%s1" % side] = _aimed("Cape_%s1" % side, "Cape_%s4" % side, Vector3(-s * 0.1, -1.0, 0.1))
		at["Cape_%s1" % side] = Vector3(s * 0.12, 1.45, 0.24)
		to["Cape_M%s1" % side] = _aimed("Cape_M%s1" % side, "Cape_M%s4" % side, Vector3(s * 0.05, -1.0, 0.0))
		at["Cape_M%s1" % side] = Vector3(s * 0.32, 1.45, 0.02)
	to["Head"] = _turned("Head", Vector3.RIGHT, 0.5)
	_pose(to, at, time)

## Swap his body (not the cloak) to the dissolving material.
func start_ash() -> void:
	for i in mesh.mesh.get_surface_count():
		if i in _CLOAK_SURFACES:
			continue
		var mat := ash_material.duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo", (mesh.get_active_material(i) as StandardMaterial3D).albedo_color)
		_worn[i] = mesh.get_surface_override_material(i)
		mesh.set_surface_override_material(i, mat)
		_ash.append(mat)

## Back to his own materials, set in DraculaVisual.tscn. (Clearing the override shows the ones inside the .glb: no burn
## glow, and a phone froze 0.3 s compiling them when he came into view.)
func stop_ash() -> void:
	for i: int in _worn:
		mesh.set_surface_override_material(i, _worn[i])
	_worn.clear()
	_ash.clear()

## Everything of him below `height` metres has burned away.
func set_ash_height(height: float) -> void:
	for mat in _ash:
		mat.set_shader_parameter("burn_height", height)

## Model-space rotation of `bone` once it points from itself to `tip` along `dir`.
func _aimed(bone: String, tip: String, dir: Vector3) -> Basis:
	var from := skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	var now := (skeleton.get_bone_global_pose(skeleton.find_bone(tip)).origin - from.origin).normalized()
	return Basis(Quaternion(now, dir.normalized())) * from.basis

func _turned(bone: String, axis: Vector3, angle: float) -> Basis:
	return Basis(axis, angle) * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis

## Blend from the current animation frame to model-space bone rotations `to` and positions `at`.
func _pose(to: Dictionary, at: Dictionary, time: float) -> void:
	animation_tree.active = false
	set_process(false)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for bone_name: String in to:
		var bone := skeleton.find_bone(bone_name)
		var parent := skeleton.get_bone_parent(bone)
		var parent_pose := skeleton.get_bone_global_pose(parent)
		var parent_basis: Basis = to.get(skeleton.get_bone_name(parent), parent_pose.basis)
		var a := skeleton.get_bone_pose_rotation(bone)
		var b := (parent_basis.orthonormalized().inverse() * (to[bone_name] as Basis).orthonormalized()).get_rotation_quaternion()
		tw.tween_method(func(w: float) -> void: skeleton.set_bone_pose_rotation(bone, a.slerp(b, w)), 0.0, 1.0, time)
		if at.has(bone_name):
			var p := skeleton.get_bone_pose_position(bone)
			var q := parent_pose.affine_inverse() * (at[bone_name] as Vector3)
			tw.tween_method(func(w: float) -> void: skeleton.set_bone_pose_position(bone, p.lerp(q, w)), 0.0, 1.0, time)
