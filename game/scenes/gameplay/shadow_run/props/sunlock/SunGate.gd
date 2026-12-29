class_name SunGate
extends Node3D

## SunGate — a gate that stands open only while sunlight falls on its crystal.
## The crystal is tested with the same rays as Dracula's shade (static casters only, so
## LevelSolver agrees with the game). The closed gate blocks Dracula's ShadeGrid cells; it
## casts no shade and doesn't block sight (bars).

signal opened_changed(open: bool)

## Gate opening along X (m); the bars are authored 4 m wide.
@export var width: float = 4.0
## Where the crystal stands (relative to the gate).
@export var crystal_position: Vector3 = Vector3(3.0, 0.0, -3.0)
@export var move_time: float = 0.45
## How far the bars sink when open (m).
@export var sink: float = 2.7

@export_group("Scene parts")
@export var bars: Node3D
@export var crystal: Node3D
@export var gem: MeshInstance3D
@export var light: MeshInstance3D   # painted pool of light under the lit crystal
@export var dim_material: Material
@export var lit_material: Material

const HALF_DEPTH := 0.4   # two 0.4 m cells
const CHECK_TIME := 0.1

var is_open: bool = false
var _grid: ShadeGrid
var _sun: SunRig
var _query := PhysicsRayQueryParameters3D.new()
var _wait: float = 0.0
var _tween: Tween

func _ready() -> void:
	set_physics_process(false)
	bars.scale.x = width / 4.0
	crystal.position = crystal_position
	_look(false)

## From ShadowRunFeature, after the ShadeGrid is built.
func setup(grid: ShadeGrid, sun: SunRig) -> void:
	_grid = grid
	_sun = sun
	is_open = lit_at(sun.get_toward_sun())
	_look(is_open)
	bars.position.y = -sink if is_open else 0.0
	_grid.set_blocked(cells(_grid), not is_open)
	set_physics_process(true)

## Is the crystal in sunlight with the sun in this direction?
func lit_at(toward_sun: Vector3) -> bool:
	return not ShadowSensor.is_point_shaded(get_world_3d().direct_space_state, _query,
		gem.global_position, toward_sun, 60.0, ShadowSensor.CASTER_LAYER_BIT)

## ShadeGrid cells the closed gate fills.
func cells(grid: ShadeGrid) -> PackedInt32Array:
	var out := PackedInt32Array()
	var h := (global_basis * Vector3(width * 0.5 - 0.01, 0.0, HALF_DEPTH - 0.01)).abs()   # a gate may be turned 90°
	var a := grid.cell_at(global_position + Vector3(-h.x, 0.0, h.z))
	var b := grid.cell_at(global_position + Vector3(h.x, 0.0, -h.z))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if grid.in_bounds(Vector2i(x, y)):
				out.append(grid.index_of(Vector2i(x, y)))
	return out

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_TIME
	var lit := lit_at(_sun.get_toward_sun())
	if lit == is_open:
		return
	is_open = lit
	_grid.set_blocked(cells(_grid), not is_open)
	_move(is_open)

func _move(open: bool) -> void:
	_look(open)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(bars, "position:y", -sink if open else 0.0, move_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	opened_changed.emit(open)

## Shows what it does: its crystal lights up, the bars sink, and rise again. The way through stays shut.
func demonstrate(seconds: float = 1.4) -> void:
	if is_open:
		return
	_move(true)
	await get_tree().create_timer(seconds, false).timeout
	if is_inside_tree() and not is_open:   # he may have lit it himself meanwhile
		_move(false)

func _look(lit: bool) -> void:
	gem.material_override = lit_material if lit else dim_material
	light.visible = lit
