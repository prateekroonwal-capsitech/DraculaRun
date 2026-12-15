class_name GlobeMap
extends Control

## The Night Road round a little village planet (Home's level map). The ground (grass and the
## road) is one tileable static image (globe/ground.svg) wrapped round the sphere by
## canvas_ui_globe_ground.gdshader. Standing on it: one candle gate per level (always upright,
## beside the road, sides taking turns, the level number on its plaque) and the village props,
## which lean outward with the curve near the planet's edge. All of it is cut from the asset
## sheet (globe_art/*.png, tools/globe_sheet). Drag to spin the planet. SkyLife sets the light. Home owns the level logic; this node only places
## things and reports gate taps. The road ends at the castle, standing on the ground.

signal door_pressed(index: int)

const TILE := Vector2(1600.0, 1240.0)   # ground.svg; its road is road_x()
const R_WORLD := 600.0        # world units per radian round the globe (matches the shader)
const ROAD_SWAY := 110.0      # a gentle wind (a big sway read as the road looping)
const FIRST_DOOR := 420.0     # road distance to level 1's gate
const DOOR_STEP := 330.0
const DOOR_SIDE := 230.0      # road half-width 75 + half a gate + a gap
const DOOR_SIZE := Vector2(176, 200)
const DOOR_SCALE := 1.35
## The sheet's gate has "1" printed on its plaque; the level number covers it.
const PLAQUE := Rect2(55, 137, 68, 50)
const PLAQUE_FILL := Color("#f1d9a8")
const PLAQUE_INK := Color("#2a1a1e")
const SHEET_GAP := 16.0       # Home's sheet sits this far above the screen bottom (its offset_bottom)
const FRICTION := 5.0         # drag momentum decay per second
const DRAG_START := 12.0      # pixels before a press becomes a drag
const PROP_DIR := "res://game/assets/sprites/single/ui/globe_art/%s.png"
const PROP_PIXELS := 1.6      # world units per sheet pixel (before the per-prop size)
const LEAN := 0.3             # how far a prop tips with the curve (1 = fully square to the surface; more reads as floating)
const CASTLE := preload("res://game/assets/sprites/single/ui/globe_art/castle.png")
const CASTLE_STOP := 1.1       # where the castle stands when the road is scrolled to its end
const CASTLE_SIZE := 1.6       # the castle is the goal: bigger than any prop
const ROOT_SINK := 0.1         # share of a prop's height below its ground point, so its roots sit in the grass
const PROP_RIM_FADE := Vector2(0.32, 0.55)   # props fade out over this facing range near the rim
const PROP_LOW_FADE := Vector2(-0.8, -0.5)   # and below the planet's middle, where standing ones would float
const DOOR_CLEAR := 300.0     # no prop stands closer than this (world units) to a gate
## One tile of village (repeats along the road every TILE.y): road distance, side of the road
## (+1 right), distance from the road's centre, sheet piece, size.
const PROP_LAYOUT := [
	[80, 1, 330, "tree_pine", 1.0], [170, -1, 360, "tree_dead", 1.0], [250, 1, 300, "grave", 0.8],
	[320, -1, 300, "tombstone", 0.8], [420, 1, 380, "cottage", 1.1], [520, -1, 330, "fence", 0.8],
	[600, 1, 330, "tree_purple", 1.0], [680, -1, 380, "tree_pine", 1.0], [760, 1, 300, "wheel", 0.7],
	[840, -1, 320, "grave_cross", 0.8], [930, 1, 350, "pumpkins", 0.8], [1010, -1, 330, "well", 0.9],
	[1090, 1, 320, "rocks", 0.8], [1180, -1, 360, "tree_dead_small", 0.9], [140, 1, 640, "tree_pine", 1.0],
	[480, -1, 650, "ruin_arch", 0.9], [860, 1, 640, "cat", 0.7], [1100, -1, 650, "lamp_post", 0.9],
	[300, 1, 560, "bush", 0.8], [700, -1, 560, "barrel", 0.7]]
## The planet fills the space between the title and the bottom sheet (drag_blocker), on any
## screen shape: as tall as that space allows (with headroom for the castle), at most this
## share of the width.
@export_range(0.3, 0.7) var globe_radius_max: float = 0.5
@export_range(0.0, 0.3) var globe_top: float = 0.14           ## top of the space, share of the height
@export var globe_sheet_overlap: float = 40.0                 ## px the planet's bottom tucks under the sheet
@export_range(0.0, 0.5) var globe_sink: float = 0.22          ## how far the planet sits lower than its space allows, share of the radius (the sheet hides the bottom)
@export_range(0.0, 1.0) var globe_headroom: float = 0.6       ## room above the planet for the castle, share of the radius
@export_range(-0.5, 0.8) var focus_angle: float = 0.22   ## where a focused gate stands (radians above the centre)
@export var door_ring: Texture2D

## Road distance at the planet's centre. Tweened by focus().
var scroll: float = 0.0
## Presses inside this control do not spin the planet (Home's bottom sheet).
var drag_blocker: Control
var _road_end: float = 0.0
var _vel: float = 0.0
var _items: Array[Dictionary] = []   # {node, world: Vector2 (tile x, road distance), spin, base scale, lean}
var _doors: Array[Dictionary] = []
var _ring: TextureRect
var _drag_from: float = -1.0
var _dragging: bool = false
var _last_motion_ms: int = 0
var _light := Vector3(0.45, 0.55, 0.7).normalized()   # towards the moon; x right, y up, z out of the screen

@onready var _ground: ColorRect = $Ground

func globe_radius_px() -> float:
	return minf(size.x * globe_radius_max, (_space_bottom() - size.y * globe_top) / (2.0 + globe_headroom))

func globe_centre_px() -> Vector2:
	return Vector2(size.x * 0.5, _space_bottom() - globe_radius_px() * (1.0 - globe_sink))

## Where the planet's bottom goes: just under the sheet's resting top edge (from its size, not
## its position, so the planet stays put while the sheet slides in).
func _space_bottom() -> float:
	if drag_blocker:
		return size.y - SHEET_GAP - drag_blocker.size.y + globe_sheet_overlap
	return size.y

static func road_x(t: float) -> float:
	return TILE.x * 0.5 + ROAD_SWAY * sin(TAU * t / TILE.y)

static func door_distance(i: int) -> float:
	return FIRST_DOOR + DOOR_STEP * i

## -1 left of the road, +1 right: level 1 on the left, then sides take turns.
static func door_side(i: int) -> float:
	return -1.0 if i % 2 == 0 else 1.0

## One gate per level (`cleared` adds a tick to its plaque) and the village props along the
## road, never on a gate.
func build(door_textures: Array[Texture2D], names: PackedStringArray, cleared: Array[bool]) -> void:
	var count := door_textures.size()
	_road_end = door_distance(count - 1) + 520.0
	for tile in range(-1, ceili(_road_end / TILE.y) + 1):   # -1: the planet shows road behind level 1 too
		for spot in PROP_LAYOUT:
			var t: float = spot[0] + tile * TILE.y
			var at := Vector2(fposmod(road_x(t) + spot[1] * spot[2], TILE.x), t)
			if t < _road_end - 120.0 and not _near_door(at, count):
				_add_prop(spot[3], at, spot[4])
	_add_item(_sprite(CASTLE, CASTLE.get_size() * PROP_PIXELS), Vector2(road_x(_road_end), _road_end), CASTLE_SIZE)
	for i in count:
		var t := door_distance(i)
		var door := TextureButton.new()
		door.ignore_texture_size = true
		door.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		door.size = DOOR_SIZE
		door.pivot_offset = Vector2(DOOR_SIZE.x * 0.5, DOOR_SIZE.y)
		door.texture_normal = door_textures[i]
		door.tooltip_text = names[i]
		var plate := StyleBoxFlat.new()
		plate.bg_color = PLAQUE_FILL
		plate.border_color = PLAQUE_INK
		plate.set_border_width_all(3)
		plate.set_corner_radius_all(6)
		var number := Label.new()
		number.text = ("%d✓" % (i + 1)) if cleared[i] else str(i + 1)
		number.theme_type_variation = &"TitleLabel"
		number.add_theme_stylebox_override("normal", plate)
		number.add_theme_font_size_override("font_size", 34)
		number.add_theme_constant_override("outline_size", 0)
		number.add_theme_color_override("font_color", PLAQUE_INK)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.position = PLAQUE.position
		number.size = PLAQUE.size
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		door.add_child(number)
		door.pressed.connect(func() -> void: door_pressed.emit(i))
		_doors.append(_add_item(door, Vector2(road_x(t) + door_side(i) * DOOR_SIDE, t), DOOR_SCALE))
	_ring = TextureRect.new()
	_ring.texture = door_ring
	_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ring.size = Vector2(230, 230)
	_ring.position = (DOOR_SIZE - _ring.size) * 0.5
	_ring.pivot_offset = _ring.size * 0.5
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.show_behind_parent = true
	var pulse := _ring.create_tween().set_loops()
	pulse.tween_property(_ring, "scale", Vector2(1.08, 1.08), 0.8).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_ring, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE)
	# Far items first, so nearer ones draw over them. Screen height only depends on the road
	# distance, so this order never changes (z_index would also lift them over Home's sheet).
	var by_distance := _items.duplicate()
	by_distance.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.world.y > b.world.y)
	for k in by_distance.size():
		move_child(by_distance[k].node, k + 1)   # Ground stays first
	_update()

## Light the planet from `dir` (towards the moon: x right, y up, z out of the screen).
func set_light(dir: Vector3) -> void:
	_light = dir.normalized()
	(_ground.material as ShaderMaterial).set_shader_parameter("light_dir", _light)

func door(i: int) -> TextureButton:
	return _doors[i].node

func set_door_texture(i: int, tex: Texture2D) -> void:
	(_doors[i].node as TextureButton).texture_normal = tex

func select(i: int) -> void:
	if _ring.get_parent():
		_ring.get_parent().remove_child(_ring)
	_doors[i].node.add_child(_ring)

## Rocks door i (a locked door was tapped).
func shake(i: int) -> void:
	var item: Dictionary = _doors[i]
	var tw := create_tween()
	for a in [0.12, -0.12, 0.0]:
		tw.tween_method(func(v: float) -> void: item.spin = v, float(item.spin), a, 0.05)

## Spins the planet so door i stands at focus_angle. Returns the tween (await its finished).
func focus(i: int, animated: bool = true) -> Tween:
	_vel = 0.0
	var target := clampf(door_distance(i) - focus_angle * R_WORLD, _min_scroll(), _max_scroll())
	if not animated:
		scroll = target
		_update()
		return null
	var tw := create_tween()
	tw.tween_property(self, "scroll", target, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw

func _min_scroll() -> float:
	return FIRST_DOOR - 0.6 * R_WORLD

## Scrolling stops with the castle standing on the planet's top (CASTLE_STOP radians above the
## centre) and the last gate just above the middle; it never comes further down.
func _max_scroll() -> float:
	return _road_end - CASTLE_STOP * R_WORLD

func _sprite(tex: Texture2D, box: Vector2 = Vector2.ZERO) -> TextureRect:
	var s := TextureRect.new()
	s.texture = tex
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s.size = box if box != Vector2.ZERO else tex.get_size()
	s.pivot_offset = Vector2(s.size.x * 0.5, s.size.y * (1.0 - ROOT_SINK))
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

## True if `at` is within DOOR_CLEAR of a gate.
func _near_door(at: Vector2, count: int) -> bool:
	for i in count:
		var t := door_distance(i)
		var door_at := Vector2(road_x(t) + door_side(i) * DOOR_SIDE, t)
		var dx := absf(fposmod(at.x - door_at.x + TILE.x * 0.5, TILE.x) - TILE.x * 0.5)   # the tile wraps sideways
		if Vector2(dx, at.y - door_at.y).length() < DOOR_CLEAR:
			return true
	return false

func _add_prop(picture: String, world: Vector2, size_k: float) -> void:
	var tex: Texture2D = load(PROP_DIR % picture)
	_add_item(_sprite(tex, tex.get_size() * PROP_PIXELS), world, size_k, true)

func _add_item(node: Control, world: Vector2, base: float = 1.0, lean: bool = false) -> Dictionary:
	add_child(node)
	var item := {node = node, world = world, spin = 0.0, base = base, lean = lean}
	_items.append(item)
	return item

## Places every item on the planet (same projection as the ground shader): front side only,
## smaller and darker towards the edge. Doors stay upright; props tip outward with the curve.
func _update() -> void:
	var centre := globe_centre_px()
	var radius := globe_radius_px()
	var k := radius / R_WORLD   # pixels per world unit at the planet's centre
	var mat := _ground.material as ShaderMaterial
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("centre", centre)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("scroll", scroll)
	for item in _items:
		var node: Control = item.node
		var world: Vector2 = item.world
		var lam := (world.x - TILE.x * 0.5) / R_WORLD
		var phi := (world.y - scroll) / R_WORLD
		var z := cos(lam) * cos(phi)
		node.visible = absf(phi) < PI * 0.5 and z > 0.0   # front side only (cos repeats every turn)
		if not node.visible:
			continue
		var d := Vector2(sin(lam), cos(lam) * sin(phi))   # from the centre, y up
		node.position = centre + radius * Vector2(d.x, -d.y) - node.pivot_offset
		var s := k * (0.55 + 0.45 * z) * float(item.base)
		node.scale = Vector2(s, s)
		node.rotation = float(item.spin) + (asin(clampf(d.x, -1.0, 1.0)) * LEAN if item.lean else 0.0)
		var shade := 0.7 + 0.3 * maxf(Vector3(d.x, d.y, z).dot(_light), 0.0)
		var alpha := smoothstep(0.0, 0.22, z)
		if item.lean:
			alpha = smoothstep(PROP_RIM_FADE.x, PROP_RIM_FADE.y, z) * smoothstep(PROP_LOW_FADE.x, PROP_LOW_FADE.y, d.y)
		node.modulate = Color(shade, shade, shade, alpha)

func _process(delta: float) -> void:
	if not _dragging and absf(_vel) > 1.0:
		scroll = clampf(scroll + _vel * delta, _min_scroll(), _max_scroll())
		_vel *= exp(-FRICTION * delta)
	_update()

# Drag to spin the planet; a press that never moves is left to the door buttons. On phones
# Godot turns touches into these mouse events (emulate_mouse_from_touch).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if get_global_rect().has_point(mb.position) and not (drag_blocker and drag_blocker.get_global_rect().has_point(mb.position)):
				_drag_from = mb.position.y
				_dragging = false
				_vel = 0.0
		else:
			if _dragging:
				get_viewport().set_input_as_handled()   # a drag is not a door press
			_drag_from = -1.0
			_dragging = false
	elif event is InputEventMouseMotion and _drag_from >= 0.0:
		var mm := event as InputEventMouseMotion
		if not _dragging and absf(mm.position.y - _drag_from) > DRAG_START:
			_dragging = true
		if _dragging:
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, (now - _last_motion_ms) / 1000.0)
			_last_motion_ms = now
			var step := mm.relative.y / (globe_radius_px() / R_WORLD)   # screen pixels → road distance
			scroll = clampf(scroll + step, _min_scroll(), _max_scroll())   # the road follows the finger
			_vel = lerpf(_vel, step / dt, 0.5) if dt < 0.1 else 0.0
