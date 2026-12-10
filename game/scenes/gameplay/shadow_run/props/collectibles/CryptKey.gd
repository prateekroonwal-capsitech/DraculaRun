class_name CryptKey
extends LostBat

## CryptKey — a key to the crypt. Picked up like a lost bat, but required: ShadowRunFeature keeps
## the crypt locked (LevelGoal.keys_left) until every key in the level is found.

## Found before the checkpoint the player went back to: gone without the pickup animation.
func restore_found() -> void:
	is_collected = true
	set_deferred("monitoring", false)
	if visual:
		visual.visible = false
