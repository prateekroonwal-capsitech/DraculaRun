class_name LostBat
extends Area3D

## LostBat — one of Dracula's bats, scattered when the day froze (optional collectible, one
## per level, placed in shade off the main route). Dracula's body (layer 2) entering the area
## collects it; ShadowRunFeature records it in the save when the level is completed
## (LevelProgress.record_bat). The bat is a billboard of a static SVG that bobs gently.

signal collected

@export var bob_height: float = 0.12
@export var bob_speed: float = 2.2
@export var visual: Node3D

var is_collected: bool = false
var _t: float = 0.0
var _base_y: float = 0.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if visual:
		_base_y = visual.position.y

func _process(delta: float) -> void:
	if visual == null or is_collected:
		return
	_t += delta
	visual.position.y = _base_y + sin(_t * bob_speed) * bob_height

func _on_body_entered(_body: Node3D) -> void:
	if is_collected:
		return
	is_collected = true
	set_deferred("monitoring", false)
	collected.emit()
	if visual:
		var tw := create_tween()
		tw.tween_property(visual, "position:y", visual.position.y + 1.6, 0.45).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(visual, "scale", Vector3.ONE * 0.2, 0.45)
		tw.tween_callback(func() -> void: visual.visible = false)

## Found before the checkpoint the player went back to: gone without the pickup animation.
func restore_found() -> void:
	is_collected = true
	set_deferred("monitoring", false)
	if visual:
		visual.visible = false
