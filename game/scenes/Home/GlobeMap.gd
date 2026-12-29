class_name GlobeMap
extends Control

## The Night Road on a little village world (Home's level map), seen from a low angle like a
## pop-up book: a big planet whose top curve (the horizon) sits under the title, the road coming
## over the horizon towards you. The ground (grass and the road) is one tileable static image
## (globe/ground.svg) wrapped round the sphere by canvas_ui_globe_ground.gdshader. Standing on it:
## one candle gate per level (always upright and readable, sides taking turns, the level number on
## its plaque) and the village (_build_village): standing cutouts that stand straight out of the
## ground under them, and flat pieces pasted on the ground. Things over the horizon are drawn under
## the ground (_back), so the planet hides whatever is behind it; the castle rises over it at the
## road's end. All art is cut from the asset sheet (globe_art/*.png, tools/globe_sheet). Drag to
## roll the planet. SkyLife sets the light. Home owns the level logic; this node only places
## things and reports gate taps.

signal door_pressed(index: int)
signal owl_hooted

const TILE := Vector2(1600.0, 1240.0)   # ground.svg; its road is road_x()
const R_WORLD := 1900.0       # world units per radian round the planet (sent to the shader): about ±600 units either side of the road fit on screen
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
const SHEET_SOLID := 20.0     # the sheet hides the ground this far in from its edge (its frame art is solid from 18 px)
const HALO := 0.07            # the glow round the planet, share of the radius (sent to the shader)
const EDGE := 0.01            # the planet's soft outline is thinner than this, share of the radius
const FLING_WINDOW_MS := 100  # a flick's speed is measured over this much of the last drag
const FLING_MAX := 1800.0     # fastest spin after a flick, road units per second
const FRICTION := 5.0         # drag momentum decay per second
const DRAG_START := 12.0      # pixels before a press becomes a drag
const PROP_DIR := "res://game/assets/sprites/single/ui/globe_art/%s.png"
const PROP_PIXELS := 1.6      # world units per sheet pixel (before the per-piece size)
const CHAIN := preload("res://game/assets/sprites/single/ui/globe_art/gate_chain.png")
const CANDLE_GLOW := preload("res://game/assets/sprites/single/ui/move/sun_glow.png")
const FLAMES: Array[Vector2] = [Vector2(29, 104), Vector2(161, 104)]   # on the gate's picture
const OWL := preload("res://game/assets/sprites/single/vfx/owl.png")   # four pictures: looks left, ahead, right, asleep
const OWL_EVERY := 4          # an owl's tree across the road from every 4th gate
const OWL_SIDE := 300.0
const OWL_WAKES := 24.0       # seconds from one hoot to the next
const CASTLE := preload("res://game/assets/sprites/single/ui/globe_art/castle.png")
const CASTLE_STOP := 1.3       # where the castle stands when the road is scrolled to its end (radians above the centre: just under the horizon)
const CASTLE_SIZE := 1.6       # the castle is the goal: bigger than any piece
const ROOT_SINK := 0.1         # share of a cutout's height below its ground point, so its roots sit in the grass
const CUTOUT_MIN_HEIGHT := 0.55   # a cutout seen from above never looks shorter than this share of its height
const CUTOUT_LEAN_MAX := 0.35     # radians (20°): the most a cutout leans with the curve, so it never looks fallen over
const DOOR_CLEAR := 250.0     # no village piece stands closer than this (world units) to a gate
## The village along the road, no pattern repeating: tall things furthest out, small things near
## the road, flat things pasted on the ground. Each band: distance from the road's centre (world
## units), its share of the pieces, and its pieces with their sizes.
const BAND_TALL := {dist = Vector2(380, 470), share = 0.4, pieces = {cottage = 1.1, tree_pine = 1.0,
	tree_purple = 1.0, tree_dead = 1.0, tree_dead_small = 0.9, lamp_post = 0.9, ruin_arch = 0.9, fence = 0.8, well = 0.9}}
const BAND_SMALL := {dist = Vector2(260, 360), share = 0.35, pieces = {grave = 0.8, tombstone = 0.8,
	grave_cross = 0.8, bush = 0.8, cat = 0.7, barrel = 0.7, pumpkins = 0.8}}
const BAND_FLAT := {dist = Vector2(250, 440), share = 0.25, pieces = {rocks = 0.8, wheel = 0.7}}
const VILLAGE_SEED := 1897        # a fixed seed: the same village every time, different all along the road
const VILLAGE_STEP := Vector2(45, 95)   # road distance between one piece and the next
const VILLAGE_GAP := 160.0        # no two pieces closer than this (world units)
const BEHIND_SHOWN := 0.35        # pieces this far over the horizon (facing, -1..0) are still drawn, under the ground: their tops show above it
## The planet is wider than the screen and sits low: its top curve (the horizon) lies between the
## title and the bottom sheet (drag_blocker), on any screen shape.
@export_range(1.0, 3.0) var globe_width: float = 1.6           ## the planet's radius, in screen widths
@export_range(0.0, 0.3) var globe_top: float = 0.14           ## top of the space under the title, share of the height
@export_range(0.0, 0.6) var horizon_share: float = 0.3        ## where the horizon sits in that space (0 top, 1 sheet)
@export var globe_sheet_overlap: float = 40.0                 ## px the space reaches under the sheet's top edge
@export_range(0.0, 1.4) var focus_angle: float = 0.76         ## where a focused gate stands (radians above the planet's centre: the middle of the view)
@export var door_ring: Texture2D

## Road distance at the planet's centre (below the screen). Tweened by focus().
var scroll: float = 0.0
## Presses inside this control do not spin the planet (Home's bottom sheet).
var drag_blocker: Control
var sky: Control   # Home's picture behind the planet
var _road_end: float = 0.0
var _vel: float = 0.0
var _items: Array[Dictionary] = []   # {node, world: Vector2 (tile x, road distance), spin, base scale, kind: gate / stand / flat, behind}
var _doors: Array[Dictionary] = []
var _ring: TextureRect
var _glows: Array[TextureRect] = []   # round the candles of the chosen gate
var _owls: Array[TextureButton] = []
var _owl_in: float = 7.0   # seconds to the next hoot
var _back: Control    # over the horizon: drawn under the ground
var _front: Control   # this side of the horizon: drawn over the ground
var _drag_from: float = -1.0
var _dragging: bool = false
var _grounds: Array[Control] = []   # the ground above the sheet, left of it, right of it, below it
var _drag_samples: Array[Vector2] = []   # (msec, scroll) over the last FLING_WINDOW_MS of a drag
var _light := Vector3(0.45, 0.55, 0.7).normalized()   # towards the moon; x right, y up, z out of the screen

@onready var _ground: ColorRect = $Ground

func _ready() -> void:
	_back = _layer()
	_front = _layer()
	move_child(_back, 0)   # under Ground
	(_ground.material as ShaderMaterial).set_shader_parameter("r_world", R_WORLD)
	(_ground.material as ShaderMaterial).set_shader_parameter("halo_width", HALO)
	_grounds = [_ground]
	for i in 3:
		_grounds.append(_ground.duplicate())
		add_child(_grounds[-1])
		move_child(_grounds[-1], _ground.get_index() + 1)

func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer

func globe_radius_px() -> float:
	return size.x * globe_width

func globe_centre_px() -> Vector2:
	return Vector2(size.x * 0.5, horizon_px() + globe_radius_px())

## The planet's top edge on screen.
func horizon_px() -> float:
	return lerpf(size.y * globe_top, _space_bottom(), horizon_share)

## Where the view ends at the bottom: just under the sheet's resting top edge (from its size, not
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

## One gate per level (`cleared` adds a tick to its plaque) and the village along the road,
## never on a gate.
func build(door_textures: Array[Texture2D], names: PackedStringArray, cleared: Array[bool]) -> void:
	var count := door_textures.size()
	_road_end = door_distance(count - 1) + 520.0
	_build_village(count)
	_add_item(_sprite(CASTLE, CASTLE.get_size() * PROP_PIXELS), Vector2(road_x(_road_end), _road_end), CASTLE_SIZE, "stand")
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
		_doors.append(_add_item(door, Vector2(road_x(t) + door_side(i) * DOOR_SIDE, t), DOOR_SCALE, "gate"))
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
	for at in FLAMES:
		var glow := _sprite(CANDLE_GLOW, Vector2(110, 110))
		glow.position = at - glow.size * 0.5
		glow.pivot_offset = glow.size * 0.5
		_glows.append(glow)
	for item in _items:
		_put(item, _front)
	_update()

## A dead tree with an owl on it across the road from every 4th gate. Returns where they stand.
func _plant_owls(count: int) -> Array[Vector2]:
	var placed: Array[Vector2] = []
	var tree: Texture2D = load(PROP_DIR % "tree_dead")
	for i in range(0, count, OWL_EVERY):
		var t := door_distance(i)
		placed.append(Vector2(road_x(t) - door_side(i) * OWL_SIDE, t))
		var stand := _sprite(tree, tree.get_size() * PROP_PIXELS)
		var owl := TextureButton.new()
		owl.ignore_texture_size = true
		owl.stretch_mode = TextureButton.STRETCH_SCALE
		owl.size = Vector2(90, 112)
		owl.position = Vector2(180, 30)   # its feet on the right branch
		var look := AtlasTexture.new()
		look.atlas = OWL
		owl.texture_normal = look
		_owl_looks(owl, 3)
		owl.pressed.connect(hoot.bind(owl))
		stand.add_child(owl)
		_owls.append(owl)
		_add_item(stand, placed[-1], 1.0, "stand")
	return placed

func _owl_looks(owl: TextureButton, picture: int) -> void:
	(owl.texture_normal as AtlasTexture).region = Rect2(picture * OWL.get_width() / 4.0, 0, OWL.get_width() / 4.0, OWL.get_height())

## The owl wakes, hoots, looks about and sleeps again.
func hoot(owl: TextureButton) -> void:
	_owl_in = OWL_WAKES
	owl_hooted.emit()
	var tw := owl.create_tween()
	for picture: int in [1, 0, 1, 2, 1]:
		tw.tween_callback(_owl_looks.bind(owl, picture))
		tw.tween_interval(0.7)
	tw.tween_callback(_owl_looks.bind(owl, 3))

## Scatters the village along the whole road (from behind level 1 to just before the castle):
## one piece every VILLAGE_STEP, on a random side, from a random band, never the same piece twice
## in a row, never on a gate or on another piece.
func _build_village(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = VILLAGE_SEED
	var placed := _plant_owls(count)
	var last := ""
	var t := FIRST_DOOR - 1.6 * R_WORLD   # the view shows road behind level 1 too
	while t < _road_end - 160.0:
		t += rng.randf_range(VILLAGE_STEP.x, VILLAGE_STEP.y)
		var roll := rng.randf()
		var band: Dictionary = BAND_TALL if roll < BAND_TALL.share else (BAND_SMALL if roll < BAND_TALL.share + BAND_SMALL.share else BAND_FLAT)
		var names: Array = band.pieces.keys()
		var piece: String = names[rng.randi() % names.size()]
		if piece == last:
			piece = names[(names.find(piece) + 1) % names.size()]
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var off := rng.randf_range(band.dist.x, band.dist.y)
		var at := Vector2(fposmod(road_x(t) + side * off, TILE.x), t)
		if not _free(at, placed, count):
			at.x = fposmod(road_x(t) - side * off, TILE.x)   # that side is taken: try the other one
			if not _free(at, placed, count):
				continue
		placed.append(at)
		last = piece
		var tex: Texture2D = load(PROP_DIR % piece)
		var flat: bool = band == BAND_FLAT
		var s := _sprite(tex, tex.get_size() * PROP_PIXELS)
		if flat:
			s.pivot_offset = s.size * 0.5   # lies on its ground point
		_add_item(s, at, band.pieces[piece], "flat" if flat else "stand")

## True if a piece at `at` would stand clear of every gate and every piece already placed.
func _free(at: Vector2, placed: Array[Vector2], count: int) -> bool:
	return not _near_door(at, count) and not placed.any(func(p: Vector2) -> bool: return _gap(p, at) < VILLAGE_GAP)

## Distance between two ground points; the ground tile wraps sideways.
static func _gap(a: Vector2, b: Vector2) -> float:
	return Vector2(absf(fposmod(a.x - b.x + TILE.x * 0.5, TILE.x) - TILE.x * 0.5), a.y - b.y).length()

## Light the planet from `dir` (towards the moon: x right, y up, z out of the screen).
func set_light(dir: Vector3) -> void:
	_light = dir.normalized()
	(_ground.material as ShaderMaterial).set_shader_parameter("light_dir", _light)

func door(i: int) -> TextureButton:
	return _doors[i].node

func set_door_texture(i: int, tex: Texture2D) -> void:
	(_doors[i].node as TextureButton).texture_normal = tex

## The ring round gate i, and light round its candles if it can be entered.
func select(i: int, lit: bool = true) -> void:
	if _ring.get_parent():
		_ring.get_parent().remove_child(_ring)
	_doors[i].node.add_child(_ring)
	for glow in _glows:
		if glow.get_parent():
			glow.get_parent().remove_child(glow)
		_doors[i].node.add_child(glow)
		glow.visible = lit

## The chosen gate's candles catch fire.
func light_candles() -> void:
	if UiMotion.reduced:
		return
	for k in _glows.size():
		_glows[k].scale = Vector2.ZERO
		var tw := _glows[k].create_tween()
		tw.tween_interval(0.12 * k)
		tw.tween_property(_glows[k], "scale", Vector2(1.7, 1.7), 0.12)
		tw.tween_property(_glows[k], "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A chain over gate i, for drop_chain().
func hang_chain(i: int) -> TextureRect:
	var chain := _sprite(CHAIN, DOOR_SIZE)
	chain.pivot_offset = DOOR_SIZE * 0.5
	_doors[i].node.add_child(chain)
	return chain

## The chain rattles, falls off and stays at the foot of the gate: its level has just been opened. `falls` is called as it goes.
func drop_chain(chain: TextureRect, falls: Callable) -> void:
	var tw := chain.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(falls)
	if not UiMotion.reduced:
		for a: float in [0.06, -0.06, 0.04, 0.0]:
			tw.tween_property(chain, "rotation", a, 0.06)
	tw.tween_property(chain, "position:y", 112.0, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chain, "rotation", 0.5, 0.35)
	tw.parallel().tween_property(chain, "scale", Vector2(0.8, 0.6), 0.35)

## Rocks door i (a locked door was tapped).
func shake(i: int) -> void:
	var item: Dictionary = _doors[i]
	var tw := create_tween()
	for a in [0.12, -0.12, 0.0]:
		tw.tween_method(func(v: float) -> void: item.spin = v, float(item.spin), a, 0.05)

## Rolls the planet so door i stands at focus_angle. Returns the tween (await its finished).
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

## Level 1 can come no lower than the middle of the view.
func _min_scroll() -> float:
	return FIRST_DOOR - focus_angle * R_WORLD

## Rolling stops with the castle standing just under the horizon (CASTLE_STOP).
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
		if _gap(at, Vector2(road_x(t) + door_side(i) * DOOR_SIDE, t)) < DOOR_CLEAR:
			return true
	return false

func _add_item(node: Control, world: Vector2, base: float, kind: String) -> Dictionary:
	var item := {node = node, world = world, spin = 0.0, base = base, kind = kind, behind = false}
	node.set_meta(&"road", world.y)
	_items.append(item)
	return item

## Moves an item into `layer`, keeping far ones (further along the road) under near ones.
func _put(item: Dictionary, layer: Control) -> void:
	var node: Control = item.node
	if node.get_parent():
		node.get_parent().remove_child(node)
	var at := 0
	while at < layer.get_child_count() and float(layer.get_child(at).get_meta(&"road")) > item.world.y:
		at += 1
	layer.add_child(node)
	layer.move_child(node, at)
	item.behind = layer == _back

## Draws only what shows of the sky and the ground: a pixel hidden behind the planet or the sheet costs a phone as much
## as any other, and half of them were hidden (a Samsung M20 ran the map at 23 fps, 2026-12-24).
func _cut_to_what_shows(centre: Vector2, radius: float) -> void:
	var horizon_at_sides := centre.y - sqrt(radius * radius - size.x * size.x * 0.25)
	_show_only(sky, Rect2(0.0, 0.0, size.x, horizon_at_sides + radius * EDGE))
	var sheet := Rect2(0.0, size.y, size.x, 0.0)
	if drag_blocker and drag_blocker.modulate.a == 1.0:   # not while it fades in
		sheet = drag_blocker.get_rect().grow(-SHEET_SOLID)
	var top := centre.y - radius * (1.0 + HALO)
	_show_only(_grounds[0], Rect2(0.0, top, size.x, sheet.position.y - top))
	_show_only(_grounds[1], Rect2(0.0, sheet.position.y, sheet.position.x, sheet.size.y))
	_show_only(_grounds[2], Rect2(sheet.end.x, sheet.position.y, size.x - sheet.end.x, sheet.size.y))
	_show_only(_grounds[3], Rect2(0.0, sheet.end.y, size.x, size.y - sheet.end.y))

static func _show_only(layer: Control, part: Rect2) -> void:
	if layer:
		RenderingServer.canvas_item_set_custom_rect(layer.get_canvas_item(), true, part.grow(1.0))   # no gaps between parts
		RenderingServer.canvas_item_set_clip(layer.get_canvas_item(), true)

## Places every item on the planet (same projection as the ground shader). Gates stand upright
## and readable, on this side of the horizon only. A standing cutout stands straight out of the
## ground under it, as a paper cutout glued to the planet would look from this low angle: upright
## at the horizon, leaning a little with the curve towards the sides (at most CUTOUT_LEAN_MAX), a
## little shorter nearer to us. Everything gets smaller towards the horizon. A flat piece lies on the ground, squashed the way the ground under it is. Over the
## horizon, pieces move under the ground, which hides all of them but their tops.
func _update() -> void:
	var centre := globe_centre_px()
	var radius := globe_radius_px()
	var k := radius / R_WORLD   # pixels per world unit, square to the view
	var mat := _ground.material as ShaderMaterial
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("centre", centre)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("scroll", scroll)
	_cut_to_what_shows(centre, radius)
	for item in _items:
		var node: Control = item.node
		var world: Vector2 = item.world
		var lam := (world.x - TILE.x * 0.5) / R_WORLD
		var phi := (world.y - scroll) / R_WORLD
		var z := cos(lam) * cos(phi)
		var gate: bool = item.kind == "gate"
		node.visible = absf(phi) < PI * 0.5 + 0.5 and z > (0.0 if gate else -BEHIND_SHOWN)
		if not node.visible:
			continue
		if (z < 0.0) != bool(item.behind):
			_put(item, _back if z < 0.0 else _front)
		var d := Vector2(sin(lam), cos(lam) * sin(phi))   # from the planet's centre, y up
		node.position = centre + radius * Vector2(d.x, -d.y) - node.pivot_offset
		var s := k * float(item.base) * (0.55 + 0.45 * maxf(z, 0.0))   # smaller towards the horizon, all alike
		node.rotation = float(item.spin)
		if gate:
			node.scale = Vector2(s, s)
		elif item.kind == "stand":
			node.rotation += clampf(atan2(d.x, d.y), -CUTOUT_LEAN_MAX, CUTOUT_LEAN_MAX)   # straight out of the ground, as seen from here
			node.scale = Vector2(s, s * clampf(d.length(), CUTOUT_MIN_HEIGHT, 1.0))
		else:
			node.scale = Vector2(s, s * maxf(z, 0.05))
		var shade := 0.7 + 0.3 * maxf(Vector3(d.x, d.y, z).dot(_light), 0.0)
		node.modulate = Color(shade, shade, shade, smoothstep(0.0, 0.22, z) if gate else 1.0)

## Speed at release from the drag's last FLING_WINDOW_MS, not one event pair: two touch events
## a millisecond apart used to read as a huge speed and send the planet spinning off.
func _fling_speed() -> float:
	if _drag_samples.size() < 2 or Time.get_ticks_msec() - _drag_samples[-1].x > FLING_WINDOW_MS:
		return 0.0   # the finger stopped before letting go: no fling
	var first: Vector2 = _drag_samples[0]
	var last: Vector2 = _drag_samples[-1]
	var seconds := maxf((last.x - first.x) / 1000.0, 0.016)
	return clampf((last.y - first.y) / seconds, -FLING_MAX, FLING_MAX)

func _process(delta: float) -> void:
	_owl_in -= delta
	if _owl_in < 0.0:
		_owl_in = OWL_WAKES
		for owl in _owls:
			if owl.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(size.x, _space_bottom())).encloses(owl.get_global_rect()):
				hoot(owl)
				break
	if not _dragging and absf(_vel) > 1.0:
		var next := scroll + _vel * delta
		scroll = clampf(next, _min_scroll(), _max_scroll())
		_vel = 0.0 if scroll != next else _vel * exp(-FRICTION * delta)   # stop dead at either end of the road
	_update()

# Drag to roll the planet; a press that never moves is left to the door buttons. On phones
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
				_drag_samples.clear()
		else:
			if _dragging:
				_vel = _fling_speed()
				get_viewport().set_input_as_handled()   # a drag is not a door press
			_drag_from = -1.0
			_dragging = false
	elif event is InputEventMouseMotion and _drag_from >= 0.0:
		var mm := event as InputEventMouseMotion
		if not _dragging and absf(mm.position.y - _drag_from) > DRAG_START:
			_dragging = true
		if _dragging:
			# Screen pixels → road distance where the focused gate stands, so the road there follows the finger.
			var step := mm.relative.y / (globe_radius_px() / R_WORLD * cos(focus_angle))
			scroll = clampf(scroll + step, _min_scroll(), _max_scroll())
			var now := float(Time.get_ticks_msec())
			_drag_samples.append(Vector2(now, scroll))
			while _drag_samples.size() > 2 and now - _drag_samples[0].x > FLING_WINDOW_MS:
				_drag_samples.pop_front()
