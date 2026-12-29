class_name FeedbackFX
extends Node3D

## FeedbackFX — one-shot bursts for level events (ShadowRunFeature owns one per level):
## a gold sparkle (key found, crypt reached), dust (sun gate bars moving), a small puff (he starts to run, the sun
## touches him) and small bats that swirl round a bitten guard.
## Uses materials of BurnFX and DeathFX, so a phone compiles no new shader for them; ShadowRunFeature
## still runs them once behind the loading curtain (first draw).

@export var sparkle: CPUParticles3D
@export var dust: CPUParticles3D
@export var puff: CPUParticles3D
@export var swirl: CPUParticles3D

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

func bats_round(at: Vector3) -> void:
	_burst(swirl, at)

func particles() -> Array[CPUParticles3D]:
	return [sparkle, dust, puff, swirl]

func _burst(p: CPUParticles3D, at: Vector3) -> void:
	p.global_position = at
	p.restart()
