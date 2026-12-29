class_name HomeScene
extends UIController

## HomeScene — the Night Road round a little village planet (GlobeMap). Each level is a candle
## gate beside the road to the castle. Tap a door to select it; the bottom sheet shows that
## level and Play. Locked doors shake and say what unlocks them.

const SETTINGS_PANEL := preload("res://game/scenes/ui/mfw/SettingsPanel.tscn")
const WARDROBE_PANEL := preload("res://game/scenes/ui/mfw/WardrobePanel.tscn")
const HUNT_PANEL := preload("res://game/scenes/ui/mfw/HuntPanel.tscn")
const SHEET_MAX_WIDTH := 1048.0   # the bottom sheet stops growing here (phone width) and stays centred
const GATES_SEEN_KEY := "map_gates_seen"   # the furthest gate the map has shown open
const WIDE_ASPECT := 0.65         # width / height above which (tablets) the title is centred on the screen

@export var level_catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
@export var select_sfx: AudioStream = preload("res://game/assets/audio/sfx/lane_whoosh.wav")
@export var music: AudioStream = preload("res://game/assets/audio/music/night_waltz.ogg")
@export var candle_sfx: AudioStream = preload("res://game/assets/audio/sfx/candle.wav")
@export var chain_sfx: AudioStream = preload("res://game/assets/audio/sfx/chain.wav")
@export var owl_sfx: AudioStream = preload("res://game/assets/audio/sfx/owl.wav")
@export var door_open: Texture2D = preload("res://game/assets/sprites/single/ui/globe_art/gate_out.png")   # its candles are lit once it is chosen
@export var door_done: Texture2D = preload("res://game/assets/sprites/single/ui/globe_art/gate.png")   # candles lit for good; GlobeMap ticks its plaque
@export var door_locked: Texture2D = preload("res://game/assets/sprites/single/ui/globe_art/gate_locked.png")
@export var sound_on: Texture2D = preload("res://game/assets/sprites/single/ui/globe_art/sound.png")
@export var sound_off: Texture2D = preload("res://game/assets/sprites/single/ui/globe_art/sound.png")   # dimmed by _update_sound_icon
const SOUND_OFF_TINT := Color(0.45, 0.42, 0.5)
## Every door open. ON during playtesting (user's request 2026-12-09); set false before release.
@export var unlock_all_levels: bool = true   # playtest aid: honoured in debug builds only

@onready var _globe: GlobeMap = %Globe
@onready var _sheet: Control = %Sheet
@onready var _thumb: TextureRect = %Thumb
@onready var _number: Label = %LevelNumber
@onready var _name: Label = %LevelName
@onready var _status: Label = %LevelStatus
@onready var _moons: HBoxContainer = %SheetMoons
@onready var _goals: GoalMoons = %SheetGoals
@onready var _drops: Label = %SheetDrops
@onready var _bat_count: Label = %BatCount
@onready var play_button: Button = %PlayButton
@onready var _sound: TextureButton = %SoundButton

var _logger: Node
var _scene: SceneManager
var _save: SaveManager
var _haptics: HapticsManager
var _selected: int = 0
static var _first_visit: bool = true   # of this session
var _leaving: bool = false
var _title_pad: Control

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
			SettingsPanel.apply_saved(_save, _audio, _haptics)
	if _audio:
		_audio.play_music(music)
		_audio.fade_music(0.0, 1.0)   # it goes on from the level, louder
	_update_sound_icon()
	_sound.pressed.connect(_on_sound_pressed)
	%SettingsButton.pressed.connect(_on_settings_pressed)
	%WardrobeButton.pressed.connect(_on_wardrobe_pressed)
	%NewCape.visible = Wardrobe.has_new(_save)
	%HuntButton.pressed.connect(_on_hunt_pressed)
	%HuntButton.visible = _save != null and not TonightsHunt.tonight(_save, level_catalog).is_empty()
	play_button.pressed.connect(_on_play_pressed)
	_build_globe()
	_bat_count.text = "Bats %d/%d" % [LevelProgress.bat_count(_save), level_catalog.get_level_count()]
	_select(LevelProgress.next_index(_save, level_catalog) if _save else 0)
	_globe.focus.call_deferred(_selected, false)
	var next := level_catalog.get_entry(_selected)
	# Only on the first visit: back from a level it costs a phone 210 MB and saves just 0.45 s.
	if _first_visit and _scene and next and next.scene_path != "" and _is_unlocked(_selected):
		_scene.preload_scene(next.scene_path)
	_first_visit = false
	_title_pad = Control.new()
	_title_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: Control = $SafeArea/Layout/TopRow
	row.add_child(_title_pad)
	row.move_child(_title_pad, 0)
	resized.connect(_fit_wide_screen)
	_fit_wide_screen.call_deferred()
	_open_sheet()
	_drop_new_chain()
	UiMotion.add_press_feedback(self)
	play_button.grab_focus.call_deferred()

## Tablets: the title sits in the middle (a blank space as wide as the bat count and sound button
## balances them) and the sheet stays phone-wide, centred.
func _fit_wide_screen() -> void:
	var wide := size.x / size.y > WIDE_ASPECT
	_title_pad.visible = wide
	_title_pad.custom_minimum_size.x = _bat_count.size.x + _sound.size.x + _title_pad.get_parent().get_theme_constant("separation")
	var side := maxf(16.0, (size.x - SHEET_MAX_WIDTH) * 0.5)
	_sheet.offset_left = side
	_sheet.offset_right = -side

## The sheet is as tall as its tallest level needs (longest name, moons row), so the planet above
## it keeps one size whichever level is picked. Slides in once that is measured.
func _open_sheet() -> void:
	var keep := _selected
	var longest := 0
	for i in level_catalog.get_level_count():
		if _entry_name(i).length() > _entry_name(longest).length():
			longest = i
	_sheet.modulate.a = 0.0
	_select(longest)
	_moons.visible = true
	for k in 2:
		await get_tree().process_frame
	_sheet.custom_minimum_size.y = _sheet.get_combined_minimum_size().y
	_select(keep)
	_sheet.modulate.a = 1.0   # with reduced motion on, slide_up() leaves it as it is
	UiMotion.slide_up(null, _sheet)

func _build_globe() -> void:
	_globe.drag_blocker = _sheet
	_globe.sky = $Sky
	$Sky.material = preload("res://game/assets/materials/opaque_picture.tres")
	$Background.hide()   # the sky covers it
	_globe.door_pressed.connect(_on_door_pressed)
	_globe.owl_hooted.connect(_play.bind(owl_sfx))
	var doors: Array[Texture2D] = []
	var names := PackedStringArray()
	var cleared: Array[bool] = []
	for i in level_catalog.get_level_count():
		doors.append(_door_texture(i))
		names.append(_entry_name(i))
		cleared.append(_is_completed(i))
	_globe.build(doors, names, cleared)

func _door_texture(i: int) -> Texture2D:
	if not _is_unlocked(i):
		return door_locked
	return door_done if _is_completed(i) or i == _selected else door_open

func _play(sound: AudioStream) -> void:
	if _audio:
		_audio.play_sfx(sound)

## A gate has been opened since the last look at the map: its chain falls off.
func _drop_new_chain() -> void:
	if _save == null:
		return
	var open := LevelProgress.next_index(_save, level_catalog)
	var seen := int(_save.get_value(GATES_SEEN_KEY, 0))
	if open == seen:
		return
	_save.set_value(GATES_SEEN_KEY, open)
	_save.save_game()
	if open > seen:
		var chain := _globe.hang_chain(open)
		if _scene and _scene.is_loading():   # not behind the loading screen
			await _scene.transition_finished
		_globe.drop_chain(chain, _play.bind(chain_sfx))

func _select(i: int) -> void:
	var was := _selected
	_selected = clampi(i, 0, level_catalog.get_level_count() - 1)
	_globe.set_door_texture(was, _door_texture(was))
	_globe.set_door_texture(_selected, _door_texture(_selected))
	_globe.select(_selected, _is_unlocked(_selected))
	var entry := level_catalog.get_entry(_selected)
	_thumb.texture = entry.thumbnail if entry else null
	_number.text = "Level %d" % (_selected + 1)
	_name.text = _entry_name(_selected)
	if not _is_unlocked(_selected):
		_status.text = "Clear %s to open" % _entry_name(_selected - 1)
		play_button.tooltip_text = "Locked"   # the button art says PLAY; the status line says what opens it
		play_button.disabled = true
	else:
		_status.text = "Cleared" if _is_completed(_selected) else "Not cleared yet"
		play_button.tooltip_text = "Play again" if _is_completed(_selected) else "Play"
		play_button.disabled = false
	_moons.visible = entry != null and _is_unlocked(_selected)
	if _moons.visible:
		_goals.show_goals(entry.goals, LevelProgress.reached_goals(_save, entry.id))
		_drops.text = "%d/%d" % [LevelProgress.best_drops(_save, entry.id), LevelProgress.DROPS_PER_LEVEL]

func _on_door_pressed(i: int) -> void:
	if _leaving:
		return
	_select(i)
	_globe.focus(i)
	if _is_unlocked(i):
		_globe.light_candles()
		_play(candle_sfx)
	else:
		_globe.shake(i)
		_play(chain_sfx)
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
		_save.set_value(SettingsPanel.MUTE_KEY, _audio.is_muted())
		_save.save_game()
	_update_sound_icon()

func _on_settings_pressed() -> void:
	if _leaving:   # Play was pressed: the level is loading
		return
	(_push(SETTINGS_PANEL, _update_sound_icon) as SettingsPanel).setup(_save, _haptics)

func _on_wardrobe_pressed() -> void:
	if _leaving:
		return
	(_push(WARDROBE_PANEL, %NewCape.hide) as WardrobePanel).setup(_save, level_catalog.get_level_count() * 3)

func _on_hunt_pressed() -> void:
	if _leaving:
		return
	var hunt := TonightsHunt.tonight(_save, level_catalog)   # asked again: midnight may have passed
	var i := level_catalog.entries.find_custom(func(e: LevelCatalogEntry) -> bool: return e.id == hunt.level)
	var panel := _push(HUNT_PANEL, func() -> void: pass) as HuntPanel
	panel.setup(_save, hunt, level_catalog.get_entry(i), i)
	panel.play_requested.connect(func() -> void:
		panel.tree_exited.connect(func() -> void:   # after _push()'s: the map runs again
			_select(i)
			_on_play_pressed())
		panel.close())

## A sheet over the map, which must not turn meanwhile.
func _push(sheet: PackedScene, closed: Callable) -> Control:
	get_tree().paused = true
	_ui_manager.push_packed(sheet)
	var panel := _ui_manager.current()
	panel.tree_exited.connect(func() -> void:
		if is_inside_tree():   # false while the app quits
			get_tree().paused = false
			closed.call())
	return panel

func _update_sound_icon() -> void:
	var muted := _audio != null and _audio.is_muted()
	_sound.texture_normal = sound_off if muted else sound_on
	_sound.self_modulate = SOUND_OFF_TINT if muted else Color.WHITE
	_sound.tooltip_text = "Sound off" if muted else "Sound on"



func _entry_name(i: int) -> String:
	var entry := level_catalog.get_entry(i)
	return entry.display_name if entry and entry.display_name != "" else "Level %d" % (i + 1)

func _is_unlocked(i: int) -> bool:
	return (unlock_all_levels and OS.is_debug_build()) or i == 0 or (_save != null and LevelProgress.is_unlocked(_save, level_catalog, i))

func _is_completed(i: int) -> bool:
	var entry := level_catalog.get_entry(i)
	return _save != null and entry != null and LevelProgress.is_completed(_save, entry.id)
