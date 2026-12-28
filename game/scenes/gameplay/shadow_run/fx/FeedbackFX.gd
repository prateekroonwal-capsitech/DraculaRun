class_name FeedbackFX
extends Node3D

## FeedbackFX — one-shot bursts for level events (ShadowRunFeature owns one per level):
## a gold sparkle (key found, crypt reached), dust (sun gate bars moving), a small puff (he starts to run, the sun
## touches him), a gold light that runs along a newly opened way and small bats that swirl round a bitten guard.
## Uses materials of BurnFX and DeathFX, so a phone compiles no new shader for them; ShadowRunFeature
## still runs them once behind the loading curtain (first draw).

@export var sparkle: CPUParticles3D
@export var dust: CPUParticles3D
@export var puff: CPUParticles3D
@export var trail: CPUParticles3D
@export var swirl: CPUParticles3D

var _run: Tween

func sparkle_at(at: Vector3) -> void:
	_burst(sparkle, at + Vector3.UP * 0.9)

## Dust along a gate `width` metres wide, turned like the gate.
func dust_at(at: Vector3, width: float, yaw: float) -> void:
	dust.emission_box_extents.x = width * 0.5
	dust.rotation.y = yaw
	_burst(dust, at + Vector3.UP * 0.15)

func puff_at(at: Vector3, tint: Color) -> void:
	puff.color = tint
	_burst(puff, at)

## The light runs along `path` (points on the ground) within `seconds`.
func run_along(path: PackedVector3Array, seconds: float) -> void:
	if _run:
		_run.kill()
	var length := 0.01
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	trail.global_position = path[0] + Vector3.UP * 0.35
	trail.restart()
	_run = create_tween()
	for i in range(1, path.size()):
		_run.tween_property(trail, "global_position", path[i] + Vector3.UP * 0.35, seconds * path[i - 1].distance_to(path[i]) / length)
	_run.tween_interval(0.05)
	_run.tween_callback(trail.set_emitting.bind(false))

func bats_round(at: Vector3) -> void:
	_burst(swirl, at)

func particles() -> Array[CPUParticles3D]:
	return [sparkle, dust, puff, trail, swirl]

func _burst(p: CPUParticles3D, at: Vector3) -> void:
	p.global_position = at
	p.restart()
