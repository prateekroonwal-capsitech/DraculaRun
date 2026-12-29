class_name CryptKey
extends LostBat

## CryptKey — a key to the crypt. Picked up like a lost bat, but required: ShadowRunFeature keeps
## the crypt locked (LevelGoal.keys_left) until every key in the level is found.

## Gone at once: the key that flies into the top bar takes its place.
func _leave() -> void:
	visual.hide()
