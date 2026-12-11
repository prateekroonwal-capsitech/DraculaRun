class_name HomeScene
extends UIController

## HomeScene — the Night Road map. Each level is a crypt door on the road from the
## village (bottom) to the castle (top). Tap a door to select it; the bottom sheet
## shows that level and Play. Locked doors shake and say what unlocks them.

const NODE_SIZE := Vector2(180, 190)
const DOOR_GAP := Vector2(185, 245)   # a door with its number: two doors closer than this overlap
const MAP_HEIGHT := 2700.0   # map_top.svg + map_bottom.svg; map_middle.svg adds a bend per repeat
const BEND_HEIGHT := 1240.0
const MUTE_KEY := "sound_muted"

@export var level_catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
@export var select_sfx: AudioStream = preload("res://game/assets/audio/sfx/lane_whoosh.wav")
@export var door_open: Texture2D = preload("res://game/assets/sprites/single/ui/map/node_open.svg")
@export var door_done: Texture2D = preload("res://game/assets/sprites/single/ui/map/node_done.svg")
@export var door_locked: Texture2D = preload("res://game/assets/sprites/single/ui/map/node_locked.svg")
@export var sound_on: Texture2D = preload("res://game/assets/sprites/single/ui/map/icon_sound_on.svg")
@export var sound_off: Texture2D = preload("res://game/assets/sprites/single/ui/map/icon_sound_off.svg")
## Every door open. ON during playtesting (user's request 2026-12-09); set false before release.
@export var unlock_all_levels: bool = true

@onready var _scroll: ScrollContainer = %Scroll
@onready var _map: Control = %Map
@onready var _road_middle: TextureRect = %RoadMiddle
@onready var _ring: TextureRect = %Ring
@onready var _sheet: Control = %Sheet
@onready var _thumb: TextureRect = %Thumb
@onready var _number: Label = %LevelNumber
@onready var _name: Label = %LevelName
@onready var _status: Label = %LevelStatus
@onready var _moons: HBoxContainer = %SheetMoons
@onready var _bat_count: Label = %BatCount
@export var moon_lit: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_lit.svg")
@export var moon_dim: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_dim.svg")
@onready var play_button: Button = %PlayButton
@onready var _sound: TextureButton = %SoundButton

var _logger: Node
var _scene: SceneManager
var _save: SaveManager
var _haptics: HapticsManager
var _doors: Array[TextureButton] = []
var _bends: int = 0   # how often map_middle.svg repeats, enough for every level's door
var _selected: int = 0
var _leaving: bool = false

func inject_services(registry: Node) -> void:
	if not registry:
		return
	_logger = registry.get_service(&"logger") as Node
	_scene = registry.get_service(&"scene") as SceneManager
	_save = registry.get_service(&"save") as SaveManager
	_haptics = registry.get_service(&"haptics") as HapticsManager
	super.inject_services(registry)   # runs _on_ready(), so the services above must be set first

func _on_ready() -> void:
	if _save:
		LevelProgress.migrate(_save, level_catalog)
		if _audio:
			_audio.mute(bool(_save.get_value(MUTE_KEY, false)))
	_update_sound_icon()
	_sound.pressed.connect(_on_sound_pressed)
	play_button.pressed.connect(_on_play_pressed)
	_build_doors()
	_bat_count.text = "Bats %d/%d" % [LevelProgress.bat_count(_save), level_catalog.get_level_count()]
	_select(LevelProgress.next_index(_save, level_catalog) if _save else 0)
	_sheet.resized.connect(_fit_map)
	_fit_map.call_deferred()
	var next := level_catalog.get_entry(_selected)
	if _scene and next and next.scene_path != "" and _is_unlocked(_selected):
		_scene.preload_scene(next.scene_path)
	UiMotion.stagger_in(_doors, 0.07)
	UiMotion.slide_up(null, _sheet)
	UiMotion.add_press_feedback(self)
	play_button.grab_focus.call_deferred()

func _build_doors() -> void:
	var spots := _plan_doors(level_catalog.get_level_count())
	_road_middle.custom_minimum_size.y = BEND_HEIGHT * _bends
	for i in level_catalog.get_level_count():
		var door := TextureButton.new()
		door.ignore_texture_size = true
		door.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		door.size = NODE_SIZE
		door.position = spots[i] - NODE_SIZE * 0.5
		door.texture_normal = _door_texture(i)
		door.tooltip_text = _entry_name(i)
		var number := Label.new()
		number.text = str(i + 1)
		number.theme_type_variation = &"TitleLabel"
		number.add_theme_font_size_override("font_size", 44)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.position = Vector2(0, NODE_SIZE.y - 6)
		number.size = Vector2(NODE_SIZE.x, 56)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		door.add_child(number)
		door.pressed.connect(_on_door_pressed.bind(i))
		_map.add_child(door)
		_doors.append(door)

## Door centres for `count` levels, level 1 first. Adds road bends until every door fits, then
## spreads the doors along the road. New levels in the catalog need no change here.
func _plan_doors(count: int) -> PackedVector2Array:
	_bends = 0
	var spots := _spots_along(1.0)
	while spots.size() < count:
		_bends += 1
		spots = _spots_along(1.0)
	for k in range(1, 30):
		var wider := _spots_along(1.0 + 0.04 * k)
		if wider.size() < count:
			break
		spots = wider
	return spots.slice(0, count)

## Every spot up the road at least `spread` door gaps from the two before it.
func _spots_along(spread: float) -> PackedVector2Array:
	var gap := DOOR_GAP * spread
	var spots := PackedVector2Array()
	for p in _road().get_baked_points():
		if p.y > 2200.0 + BEND_HEIGHT * _bends or p.y < 560.0:   # between the village and the castle
			continue
		var clear := true
		for s in spots.slice(-2):
			clear = clear and (absf(p.x - s.x) >= gap.x or absf(p.y - s.y) >= gap.y)
		if clear:
			spots.append(p)
	return spots

## The centre line of the road drawn in map_top / map_middle / map_bottom.svg, from the village up.
func _road() -> Curve2D:
	var road := Curve2D.new()
	var base := Vector2(0, BEND_HEIGHT * _bends)
	road.add_point(Vector2(540, 2700) + base, Vector2.ZERO, Vector2(20, -400))
	for b in range(_bends, -1, -1):
		var at := Vector2(0, BEND_HEIGHT * b)
		if b == _bends:
			road.add_point(Vector2(560, 1900) + at, Vector2(40, 100), Vector2(-40, -100))
		else:
			road.add_point(Vector2(650, 1900) + at, Vector2(20, 100), Vector2(-20, -100))
		road.add_point(Vector2(320, 1590) + at, Vector2(-20, 100), Vector2(20, -100))
		road.add_point(Vector2(720, 1280) + at, Vector2(20, 100), Vector2(-20, -100))
		road.add_point(Vector2(380, 970) + at, Vector2(-20, 100), Vector2(20, -100))
	road.add_point(Vector2(650, 660), Vector2(20, 100), Vector2(-20, -100))
	road.add_point(Vector2(540, 420), Vector2(-20, 50))
	return road

func _door_texture(i: int) -> Texture2D:
	if not _is_unlocked(i):
		return door_locked
	return door_done if _is_completed(i) else door_open

func _select(i: int) -> void:
	_selected = clampi(i, 0, level_catalog.get_level_count() - 1)
	var door := _doors[_selected]
	_ring.position = door.position + NODE_SIZE * 0.5 - _ring.size * 0.5
	_ring.pivot_offset = _ring.size * 0.5
	var pulse := _ring.create_tween().set_loops()
	pulse.tween_property(_ring, "scale", Vector2(1.08, 1.08), 0.8).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_ring, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE)
	var entry := level_catalog.get_entry(_selected)
	_thumb.texture = entry.thumbnail if entry else null
	_number.text = "Level %d" % (_selected + 1)
	_name.text = _entry_name(_selected)
	if not _is_unlocked(_selected):
		_status.text = "Clear %s to open" % _entry_name(_selected - 1)
		play_button.text = "Locked"
		play_button.disabled = true
	else:
		_status.text = "Cleared" if _is_completed(_selected) else "Not cleared yet"
		if entry and LevelProgress.has_bat(_save, entry.id):
			_status.text += " · bat found"
		play_button.text = "Play again" if _is_completed(_selected) else "Play"
		play_button.disabled = false
	_moons.visible = _is_completed(_selected)
	if _moons.visible:
		var best := int(_save.progression_data.level_stars.get(entry.id, 0))
		var moons := _moons.get_children()
		for m in moons.size():
			(moons[m] as TextureRect).texture = moon_lit if m < best else moon_dim

## Room below the road for the bottom sheet, so the lowest door (level 1) scrolls clear of it.
func _fit_map() -> void:
	_map.custom_minimum_size.y = MAP_HEIGHT + BEND_HEIGHT * _bends + _sheet.size.y
	_scroll_to_selected.call_deferred()

func _scroll_to_selected() -> void:
	_scroll.scroll_vertical = _scroll_target()

## Scroll that puts the selected door 40% down the screen, clear of the bottom sheet.
func _scroll_target() -> int:
	var y := _doors[_selected].position.y + NODE_SIZE.y * 0.5
	return int(y - _scroll.size.y * 0.4)

# Mouse drag scrolls the map on desktops (ScrollContainer drag-scrolls only on touchscreens).
var _mouse_drag_from := -1.0
var _mouse_dragged := false

func _input(event: InputEvent) -> void:
	if DisplayServer.is_touchscreen_available():
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed and not _sheet.get_global_rect().has_point(mb.position):
			_mouse_drag_from = mb.position.y
			_mouse_dragged = false
		elif not mb.pressed:
			if _mouse_dragged:
				get_viewport().set_input_as_handled()   # a drag is not a door press
			_mouse_drag_from = -1.0
			_mouse_dragged = false
	elif event is InputEventMouseMotion and _mouse_drag_from >= 0.0:
		var mm := event as InputEventMouseMotion
		if not _mouse_dragged and absf(mm.position.y - _mouse_drag_from) > 12.0:
			_mouse_dragged = true
		if _mouse_dragged:
			_scroll.scroll_vertical -= int(mm.relative.y)

func _on_door_pressed(i: int) -> void:
	if _leaving:
		return
	_select(i)
	create_tween().tween_property(_scroll, "scroll_vertical", _scroll_target(), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not _is_unlocked(i):
		_shake(_doors[i])
		if _haptics:
			_haptics.light()

func _on_play_pressed() -> void:
	if _leaving or not _is_unlocked(_selected):
		return
	var entry := level_catalog.get_entry(_selected)
	if entry == null or entry.scene_path == "" or _scene == null:
		return
	_leaving = true
	play_button.disabled = true
	if _haptics:
		_haptics.medium()
	if _audio and select_sfx:
		_audio.play_sfx(select_sfx)
	_scene.go_to(entry.scene_path)

func _on_sound_pressed() -> void:
	if _audio == null:
		return
	_audio.mute(not _audio.is_muted())
	if _save:
		_save.set_value(MUTE_KEY, _audio.is_muted())
		_save.save_game()
	_update_sound_icon()

func _update_sound_icon() -> void:
	var muted := _audio != null and _audio.is_muted()
	_sound.texture_normal = sound_off if muted else sound_on
	_sound.tooltip_text = "Sound off" if muted else "Sound on"

func _shake(c: Control) -> void:
	var x := c.position.x
	var tw := c.create_tween()
	tw.tween_property(c, "position:x", x + 12.0, 0.04)
	tw.tween_property(c, "position:x", x - 12.0, 0.06)
	tw.tween_property(c, "position:x", x, 0.05)

func _entry_name(i: int) -> String:
	var entry := level_catalog.get_entry(i)
	return entry.display_name if entry and entry.display_name != "" else "Level %d" % (i + 1)

func _is_unlocked(i: int) -> bool:
	return unlock_all_levels or i == 0 or (_save != null and LevelProgress.is_unlocked(_save, level_catalog, i))

func _is_completed(i: int) -> bool:
	var entry := level_catalog.get_entry(i)
	return _save != null and entry != null and LevelProgress.is_completed(_save, entry.id)
