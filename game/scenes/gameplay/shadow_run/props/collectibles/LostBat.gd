class_name LostBat
extends Area3D

## LostBat — one of Dracula's bats, scattered when the day froze (optional collectible, one
## per level, placed in shade off the main route). Dracula's body (layer 2) entering the area
## collects it; ShadowRunFeature records it in the save when the level is completed
## (LevelProgress.record_bat). The bat is a billboard of a static SVG that bobs gently; found, it flies off over the roofs.

signal collected

@export var bob_height: float = 0.12
@export var bob_speed: float = 2.2
@export var visual: Node3D

var is_collected: bool = false
var _t: float = 0.0
var _base_y: float = 0.0
var _way: Curve3D       # its flight, once found
var _gone: float = 0.0  # m along it

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if visual:
		_base_y = visual.position.y

func _process(delta: float) -> void:
	_t += delta
	if _way:
		_gone += minf(2.0 + 3.0 * _t, 8.0) * delta
		visual.global_position = Crow.along(_way, _gone) + Vector3.UP * 0.12 * sin(_t * 14.0)
		if Crow.has_left(visual, Vector3.ZERO):
			visual.hide()
			set_process(false)
		return
	if visual == null or is_collected:
		return
	visual.position.y = _base_y + sin(_t * bob_speed) * bob_height

func _on_body_entered(_body: Node3D) -> void:
	if is_collected:
		return
	is_collected = true
	set_deferred("monitoring", false)
	collected.emit()
	_leave()

func _leave() -> void:
	_t = 0.0
	_way = Crow.way_out(visual, global_position)
	set_process(true)

## Found before the checkpoint the player went back to: gone without the pickup animation.
func restore_found() -> void:
	is_collected = true
	set_deferred("monitoring", false)
	if visual:
		visual.visible = false
