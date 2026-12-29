class_name BloodDrop
extends LostBat

## BloodDrop — one of the drops of blood in each level (LevelProgress.DROPS_PER_LEVEL), never needed to win.
## ShadowRunFeature counts them; the most found in one run is saved when the level is completed.

## Only a drop on the screen bobs (OnScreen notifier, BloodDrop.tscn): the others cost a phone nothing.
func _ready() -> void:
	super()
	set_process(false)

## Gone at once: the one that flies into the top bar (ShadowRunHUD.fly_drop) takes its place.
func _on_body_entered(_body: Node3D) -> void:
	if is_collected:
		return
	restore_found()
	collected.emit()
