class_name FeedbackFX
extends Node3D

## FeedbackFX — one-shot bursts for level events (ShadowRunFeature owns one per level):
## a gold sparkle (key found, crypt reached) and a dust puff (sun gate bars moving).
## Uses BurnFX's two materials, so a phone compiles no new shader for them; ShadowRunFeature
## still runs them once behind the loading curtain (first draw).

@export var sparkle: CPUParticles3D
@export var dust: CPUParticles3D

func sparkle_at(at: Vector3) -> void:
	_burst(sparkle, at + Vector3.UP * 0.9)

## Dust along a gate `width` metres wide, turned like the gate.
func dust_at(at: Vector3, width: float, yaw: float) -> void:
	dust.emission_box_extents.x = width * 0.5
	dust.rotation.y = yaw
	_burst(dust, at + Vector3.UP * 0.15)

func particles() -> Array[CPUParticles3D]:
	return [sparkle, dust]

func _burst(p: CPUParticles3D, at: Vector3) -> void:
	p.global_position = at
	p.restart()
