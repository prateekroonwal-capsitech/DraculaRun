class_name ShadowRunFeature
extends GameFeature

## ShadowRunFeature — one puzzle level's lifecycle. Core loop:
##   adjust the sun → shadows (and the ShadeGrid's walkable cells) change →
##   push the move stick → Dracula walks through the shade
##   → repeat until the goal.
##
##   SceneManager loads levels/LevelNN.tscn → inject_services() → initialize(deps)
##   → _setup(): configure sun from the level, place Dracula on Start, build the
##     ShadeGrid, arm the sun's exposure guard → GameManager.start()
##   → goal reached: LevelProgress.complete() → Level Complete panel (Next/Retry/Home)
##   → burned (exposure 100): ash-and-bats death → Game Over panel (Retry/Home)
##   → caught (a villager's attack lands): bats death → Game Over ("caught")
##
## Stealth: VillagerController and HideSpot nodes anywhere under the level are found at
## setup and wired here. Tapping a hiding spot walks Dracula to
## its Entry through shade and hides him there: invisible to villagers, safe from the sun
## (sensor shielded, sun guard off). Pushing the stick makes him leave, if his spot's cell
## is still shaded.
##
## Gameplay systems (grid, sensor, sun, camera, previews) are scene nodes handed in via
## @export and configured here — they are not shared services. Shared services arrive
## through inject_services()/initialize() only.

## Emitted when level warm-up, camera positioning and shade grid setup are complete.
signal level_ready
signal state_changed(new_state: LevelState)

enum LevelState {
	LOADING,
	INTRO,
	PLAYING,
	PAUSED,
	DEAD,
	WON
}

var state: LevelState = LevelState.LOADING

const HOME_SCENE := "res://game/scenes/Home/Home.tscn"
const LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/LevelCatalog.gd")
const ShadowLevel = preload("res://game/scenes/gameplay/shadow_run/level/ShadowLevel.gd")
## SaveManager key for the player's sun control choice ("joystick" / "slider").
const SETTINGS_PANEL := preload("res://game/scenes/ui/mfw/SettingsPanel.tscn")

@export_group("Startup & Safety")
## Grace period (seconds) at level start where exposure damage is suppressed.
@export var start_exposure_grace_period: float = 1.0

var _exposure_grace_timer: float = 0.0

func _log(msg: String) -> void:
	if _logger:
		_logger.debug("ShadowRun: " + msg, { "ms": Time.get_ticks_msec() })

func set_state(new_state: LevelState) -> void:
	if state == new_state:
		return
	var old_state := state
	state = new_state
	if old_state == LevelState.PLAYING:
		_touches.clear()   # input stops outside PLAYING: a finger lifted now would stay counted (a false pinch later)
		dracula.flight.show_landing(Vector3.INF)
	_log("State transition: %s -> %s" % [_state_name(old_state), _state_name(new_state)])
	state_changed.emit(new_state)

	for v in _villagers:
		v.set_active(state == LevelState.PLAYING or state == LevelState.PAUSED)
	if _feedback:
		_feedback.set_playing(state == LevelState.PLAYING)
	match state:
		LevelState.PLAYING:
			_running = true
			dracula.activate()
			sensor.set_active(true)
			set_process(true)
			set_physics_process(true)
			_exposure_grace_timer = start_exposure_grace_period
			if _bus:
				_bus.level_started.emit(str(level.level_number))
		LevelState.INTRO:
			_running = false
			set_process(false)
			set_physics_process(false)
		LevelState.PAUSED:
			_running = false
			set_process(false)
			set_physics_process(false)
			if _bus:
				_bus.game_paused.emit()
		LevelState.DEAD:
			_running = false
			set_process(false)
			set_physics_process(false)
			if _bus:
				_bus.player_died.emit()
		LevelState.WON:
			_running = false
			set_process(false)
			set_physics_process(false)
			if _bus:
				_bus.level_completed.emit(str(level.level_number))

func _state_name(s: LevelState) -> String:
	match s:
		LevelState.LOADING: return "LOADING"
		LevelState.INTRO: return "INTRO"
		LevelState.PLAYING: return "PLAYING"
		LevelState.PAUSED: return "PAUSED"
		LevelState.DEAD: return "DEAD"
		LevelState.WON: return "WON"
	return "UNKNOWN"

@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
## The level root (set by each levels/LevelNN.tscn on its Game/ShadowRunFeature node).
@export var level: ShadowLevel
@export var dracula: DraculaController
@export var sun_rig: SunRig
@export var sensor: ShadowSensor
@export var run_camera: RunCameraController
@export var hud: ShadowRunHUD
@export var debug_overlay: ShadowDebugOverlay
## Ring that answers a tap on a hiding spot (fx/MoveMarker.tscn).
@export var move_marker: MoveMarker
@export var level_complete_panel: PackedScene
@export var game_over_panel: PackedScene
## After this many lost tries of a level in a row the Game Over sheet offers to show the way, and after that to skip the level.
@export var help_after_tries: int = 3
## Act opening cards (ShadowLevel.act_title) and the night ending after the last level.
@export var story_card: PackedScene = preload("res://game/scenes/ui/mfw/StoryCard.tscn")
@export var ending_art: Texture2D = preload("res://game/assets/sprites/single/ui/story/ending_night.png")
@export var ending_title: String = "The Night Comes Back"
@export_multiline var ending_text: String = "The bells fall silent. The Order's machine creaks to a stop, and the sun, at last, goes down.
Count Shadow steps out of his crypt and takes a long, unhurried walk. He has earned it."
@export var pause_panel: PackedScene

@export_group("Touch")
## A press in the play view becomes a stick push once it moves more than this (viewport px,
## canvas is 1080 wide) or is held longer than drag_start_time; otherwise it is a TAP.
@export var drag_start_distance: float = 25.0
## How far ahead of Dracula the stick aims (m) at a light and a full push.
@export var stick_reach: Vector2 = Vector2(1.0, 2.6)
## The push sets his speed: below this he walks (faster the further you push), above it he
## speeds up to a full run at a full push (DraculaController.speed_for_push).
@export_range(0.0, 1.0) var stick_run_push: float = 0.65
@export var drag_start_time: float = 0.15
## Path updates per second while dragging (only when the target cell changes).
@export var drag_repath_rate: float = 12.0
## Stopped at the edge of his shade, the stick must point on at the next shade this long before he hops over ...
@export var drag_hop_hold_time: float = 0.2
## ... or, pushed all the way, runs over a strip too wide to hop (ShadeGrid.max_hop_distance). Long enough to see him shy back first.
@export var run_over_hold_time: float = 0.45

@export_group("Sunrise run")
## The light comes up the road by this share of its distance to him each second, but never slower than sunrise_creep (m/s): it stays
## in sight behind him however fast he runs, and close to him it is slow enough to get away from.
@export var sunrise_chase: float = 1.2
@export var sunrise_creep: float = 0.8
## Where he stands on the screen (0 top, 1 bottom).
@export_range(0.0, 1.0) var sunrise_anchor_y: float = 0.46
## Seconds before it starts: time to read the hint.
@export var sunrise_wait: float = 3.0
## From this level on a bite brings him a bat: once the Fly button turns him into bats and takes him over a gap of sun up to this wide (m).
@export var flight_from_level: int = 7
@export var flight_reach: float = 6.0
## Where he waits / stops: each lit neighbour of a cell costs this many cells of distance,
## so he stands a step inside the shadow rather than on its sunny edge (0 = off).
@export var edge_penalty: float = 2.0
@export_group("Sun control")
## On: the sun refuses angles that would put Dracula's footprint in sunlight (it stops at
## the last safe angle and the control flashes red). Off (default): the sun moves freely;
## sunlight fills the exposure meter and he burns when it is full.
@export var sun_guard_enabled: bool = false:
	set(v):
		sun_guard_enabled = v
		if sun_rig and _is_level_ready:
			sun_rig.guard = _sun_is_safe if v and not level.auto_sun else Callable()
## Used until the player picks a mode in the Pause panel (then the saved choice wins).
@export var default_sun_mode: SunInput.Mode = SunInput.Mode.JOYSTICK
## Light the crypt door's glow ring when Dracula's shade connects to it. Off: the glow
## gave the puzzle's answer away the moment the right sun angle was crossed.
@export var show_goal_connection: bool = false
## A sun turn counts each time the sun's target comes to rest (held still for
## turn_rest_time, or let go) more than this many degrees on either axis from where the
## last counted turn left it. Nudges below it add up until they pass it.
@export var turn_min_degrees: float = 4.0
## How long the sun's target must hold still under a held thumb to count as a resting
## place (so one long hold through two angles is two turns).
@export var turn_rest_time: float = 0.3
## Tapping the spot he hides in makes him step out for this long (seen by villagers, in
## the sun's reach) and hide again with a fresh max_hide_time.
@export var rehide_delay: float = 0.6
## The Hide button shows when a free hiding spot's entry is this close (m).
@export var hide_button_range: float = 2.5
## Camera distance behind Dracula per mode, so he sits in the lower-middle of the
## visible play view (joystick: view runs to the bottom; slider: view ends above the strip).
@export var camera_distance_joystick: float = 4.0
@export var camera_distance_slider: float = 5.5

@export_group("Stealth")
## Camera focus time on Dracula when a villager catches him (s).
@export var caught_focus_time: float = 1.5

## Staying behind a villager this long (s) fills the fangs over his head; then Dracula bites by himself.
@export var bite_fill_time: float = 0.6
## This close behind him (m) he bites at once: at a full run he would be past him before the fangs fill.
@export var bite_touch: float = 1.2
## The bite freezes time this long (real seconds).
@export var bite_freeze: float = 0.09
@export var bite_sfx: AudioStream = preload("res://game/assets/audio/sfx/bite.wav")

@export_group("Event feedback")
## One-shot bursts (key sparkle, gate dust): FeedbackFX.tscn.
@export var feedback_fx_scene: PackedScene = preload("res://game/scenes/gameplay/shadow_run/fx/FeedbackFX.tscn")
## Steps, the sliding sun, the edge of the shade, the burn, the street, the win, the music: RunFeedback.tscn.
@export var feedback_scene: PackedScene = preload("res://game/scenes/gameplay/shadow_run/fx/RunFeedback.tscn")
## Sounds for the other events (empty slots play nothing).
@export var key_sfx: AudioStream = preload("res://game/assets/audio/sfx/key.wav")
@export var gate_open_sfx: AudioStream = preload("res://game/assets/audio/sfx/gate_open.wav")
@export var gate_close_sfx: AudioStream = preload("res://game/assets/audio/sfx/gate_close.wav")
@export var alert_sfx: AudioStream = preload("res://game/assets/audio/sfx/spotted.wav")
@export var crypt_sfx: AudioStream = preload("res://game/assets/audio/sfx/door_thud.wav")
## Camera shake (strength, seconds) per event: medium tier for keys and gates, small for the rest.
@export var key_shake := Vector2(0.06, 0.18)
@export var gate_shake := Vector2(0.12, 0.3)
@export var alert_shake := Vector2(0.08, 0.2)
@export var crypt_shake := Vector2(0.1, 0.35)
## Seconds between "spotted" flashes, however many guards see him.
@export var alert_cooldown: float = 1.2
## Beat between reaching the crypt and the win panel (seconds).
@export var win_panel_delay: float = 0.35

@export_group("Intro")
@export var title_time: float = 1.2
## EDITOR ONLY: when a level is launched directly (F6) there is no Boot → GameService.
## With this on, the feature boots GameService itself. Never active in exported builds.
@export var editor_f6_fallback: bool = true

var _game: GameManager
var _scene: SceneManager
var _ui: UIManager
var _save: SaveManager
var _audio: AudioManager
var _haptics: HapticsManager
var _bus: Node
var _logger: Node

var _running: bool = false
var _finished: bool = false
var _leaving: bool = false
var _is_level_ready: bool = false
var _sun_dragging: bool = false
var _pending_move: Variant = null   # move_to() asked for while the shade was updating
var _clock: float = 0.0
var _fx: FeedbackFX
var _feedback: RunFeedback
var _last_alert_time := -INF
var _last_block_time: float = -10.0
var _sun_mode: SunInput.Mode = SunInput.Mode.JOYSTICK
# Move finger: the one touch (-1 = mouse) that started in the play view.
const NO_FINGER := -99
const KEY_FINGER := -98   # the movement keys act as a finger on a hidden stick (PC)
const EDGE_REACH := 1.2   # m: this near the end of his shade he may cross the sun (he waits a step inside it)
var _keys_held: bool = false
var _finger: int = NO_FINGER
var _finger_start: Vector2 = Vector2.ZERO
var _finger_pos: Vector2 = Vector2.ZERO
# nearest_with_label is a ring search (ms per call on phones): reuse it while the target
# cell, Dracula's shade region and the shade pass are unchanged.
var _nearest_key: Vector4i = Vector4i(-1, -1, -1, -1)
var _nearest_cell: Vector2i = Vector2i(-1, -1)
var _finger_time: float = 0.0
var _move_dragging: bool = false
const MOVE_STICK_SCENE := preload("res://game/scenes/ui/mfw/MoveStick.tscn")
var _stick_node: MoveStick

func _move_stick() -> MoveStick:
	if _stick_node == null and hud:
		_stick_node = MOVE_STICK_SCENE.instantiate() as MoveStick
		hud.get_parent().add_child(_stick_node)
	return _stick_node

## Current stick push (screen axes, length 0..1), or zero when the stick is hidden. The
## movement keys push it all the way (run), with no stick on screen.
func stick_push() -> Vector2:
	if _finger == KEY_FINGER:
		return _key_push()
	return _stick_node.stick() if _stick_node else Vector2.ZERO

func _key_push() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

## Movement keys start, steer and end a move drag the same way the touch stick does.
func _key_drag() -> void:
	var pushing := _key_push() != Vector2.ZERO
	if pushing and not _keys_held and _finger == NO_FINGER:   # a fresh press: a refused start (say, hidden) is not retried every frame
		_finger = KEY_FINGER
		_finger_time = _clock
		_begin_move_drag()
	elif not pushing and _finger == KEY_FINGER:
		_finger = NO_FINGER
		if _move_dragging:
			_end_move_drag()
	_keys_held = pushing
var _drag_dest: Vector2i = Vector2i(-1, -1)
var _drag_world_pos: Vector3 = Vector3.ZERO
var _repath_wait: float = 0.0
var _cross_since: float = -1.0     # since when the stick has pointed across a strip of sun
var _fly_wait: float = 0.0
var _ray_query: PhysicsRayQueryParameters3D
var _scaler: RenderScaler   # phones only
var _path_points: PackedVector3Array = PackedVector3Array()
var _raw_path_points: PackedVector3Array = PackedVector3Array()
var _touches: Dictionary = {}
var _last_pinch_dist: float = -1.0
var _queued_touch_events: Array[Dictionary] = []
var _villagers: Array[VillagerController] = []
var _hide_spots: Array[HideSpot] = []
var _bite_target: VillagerController   # the villager whose fangs are filling
var _bite_fill: float = 0.0            # 0..1; full = bite
var _hidden_spot: HideSpot          # where Dracula is hidden (null = not hidden)
## Set by _leave() when the same level reloads (Retry / Restart); static so it survives the reload.
static var _skip_intro_for: String = ""
## Checkpoint taken when a sun turn begins ({scene, pos, yaw, az, el, clock, turns, villagers}); static so
## "Back to last sun turn" on Game Over can reload the level and restore it.
static var _checkpoint: Dictionary = {}
static var _use_checkpoint: bool = false
## The level (scene path) that shows its way until it is won or left (Game Over sheet, "Show me the way").
static var _help_for: String = ""
var _keys: Array[CryptKey] = []   # find them all to unlock the crypt
var _bats: Array[LostBat] = []      # the level's lost bat(s); found ones are saved on completion
var _drops: Array[BloodDrop] = []   # drops of blood; how many he found is saved on completion
var _sun_turns: int = 0            # sun turns this attempt (scored against level.par_sun_turns)
var _turn_from: Vector2             # sun target (az, el) when the current sun drag began
var _rest_angle: Vector2 = Vector2.INF   # sun target where the last counted turn ended (the start until then)
var _still_angle: Vector2 = Vector2.INF  # sun target while it holds still under the thumb
var _still_time: float = 0.0
var _hide_target: HideSpot          # spot he is walking to
var _pending_hide: HideSpot         # hide tap made while the shade was updating
var _pick_query: PhysicsRayQueryParameters3D
var _auto_sun_clock: float = 0.0
var _light_edge: float = 0.0           # sunrise run: world z the light has reached, behind him
var _coach: TutorialCoach
var _entry_id: String = ""         # this level's catalog id (progress is saved by id)
var _goals: Array[LevelCatalogEntry.Goal] = LevelCatalogEntry.new().goals   # this level's three goals
var _was_seen: bool = false         # a guard caught sight of him in this attempt
var _worst_burn: float = 0.0        # the fullest the ring has been in this attempt

func _queue_touch_event(type: String, index: int, pos: Vector2) -> void:
	if type == "MOVE" and not _queued_touch_events.is_empty():
		var last: Dictionary = _queued_touch_events[-1]
		if last.get("type") == "MOVE" and last.get("index") == index:
			last["pos"] = pos
			return
	_queued_touch_events.append({"type": type, "index": index, "pos": pos})

# ── Injection ─────────────────────────────────────────────────────────────

## Adapter for SceneManager's convention-based scene injection.
func inject_services(registry: Node) -> void:
	if not registry:
		return
	initialize({
		"game": registry.get_service(&"game"),
		"scene": registry.get_service(&"scene"),
		"ui": registry.get_service(&"ui"),
		"save": registry.get_service(&"save"),
		"audio": registry.get_service(&"audio"),
		"haptics": registry.get_service(&"haptics"),
		"bus": registry.get_service(&"bus"),
		"logger": registry.get_service(&"logger"),
	})

func initialize(dependencies: Dictionary) -> void:
	if _initialized:
		return
	super.initialize(dependencies)
	_game = dependencies.get("game") as GameManager
	_scene = dependencies.get("scene") as SceneManager
	_ui = dependencies.get("ui") as UIManager
	_save = dependencies.get("save") as SaveManager
	_audio = dependencies.get("audio") as AudioManager
	_haptics = dependencies.get("haptics") as HapticsManager
	_bus = dependencies.get("bus") as Node
	_logger = dependencies.get("logger") as Node
	if run_camera:
		run_camera.logger = _logger
	if level == null:
		level = _find_ancestor_level()
	if _game == null or _scene == null or _ui == null or _bus == null or level == null:
		push_error("ShadowRunFeature: missing required dependency (game/scene/ui/bus/level)")
		return
	_setup.call_deferred()

func _ready() -> void:
	process_physics_priority = 20   # after Dracula (0) and ShadowSensor (10)
	set_process(false)
	set_physics_process(false)      # PDF §4: idle until the level starts
	_ray_query = PhysicsRayQueryParameters3D.new()
	_pick_query = PhysicsRayQueryParameters3D.new()
	_pick_query.collide_with_areas = true
	_pick_query.collide_with_bodies = false
	_pick_query.collision_mask = HideSpot.HIDE_LAYER_BIT
	if RenderScaler.wanted:
		_scaler = RenderScaler.new()
		add_child(_scaler)
		_scaler.setup(run_camera, hud.get_parent(), func() -> bool: return state == LevelState.PLAYING and _running)
	if editor_f6_fallback and OS.has_feature("editor") and not _initialized:
		_editor_fallback_boot.call_deferred()

func _find_ancestor_level() -> ShadowLevel:
	var node := get_parent()
	while node:
		if node is ShadowLevel:
			return node as ShadowLevel
		node = node.get_parent()
	return null

# ── Setup ─────────────────────────────────────────────────────────────────

func is_ready() -> bool:
	return _is_level_ready

func _setup() -> void:
	_log("_setup START")
	if level == null:
		level = _find_ancestor_level()
	if level == null:
		push_error("ShadowRunFeature._setup: level root is null!")
		return

	if level.grid == null:
		level.grid = level.get_node_or_null("ShadeGrid") as ShadeGrid
	if level.start == null:
		level.start = level.get_node_or_null("Start") as Marker3D
	if level.goal == null:
		level.goal = level.get_node_or_null("Goal") as LevelGoal

	if catalog and is_instance_valid(level):
		var sc_path := level.scene_file_path
		var entry := catalog.get_entry_by_scene(sc_path)
		if entry:
			_entry_id = entry.id
			_goals = entry.goals
			var idx := catalog.get_index_by_scene(sc_path)
			level.level_number = idx + 1
			level.level_title = entry.display_name
			_log("catalog matched level %d '%s'" % [level.level_number, level.level_title])
		elif level.name.begins_with("Level"):
			var digits := level.name.trim_prefix("Level")
			if digits.is_valid_int():
				var num := digits.to_int()
				level.level_number = num
				var cat_entry := catalog.get_entry(num - 1)
				if cat_entry:
					level.level_title = cat_entry.display_name
					_log("fallback level name matched level %d '%s'" % [level.level_number, level.level_title])

	# 1. Apply the level's start sun angle synchronously before anything queries or renders
	var grid := level.grid
	_log("Configuring SunRig: az=[%.1f, %.1f] el=[%.1f, %.1f] start=(%.1f, %.1f)" % [
		level.azimuth_min, level.azimuth_max, level.elevation_min, level.elevation_max,
		level.sun_start_azimuth, level.sun_start_elevation
	])
	sun_rig.configure(level.azimuth_min, level.azimuth_max, level.elevation_min, level.elevation_max,
		level.sun_start_azimuth, level.sun_start_elevation)
	# Back to last sun turn: restore that checkpoint; any other load starts clean.
	var cp: Dictionary = _checkpoint if _use_checkpoint and _checkpoint.get("scene", "") == level.scene_file_path else {}
	_use_checkpoint = false
	if cp.is_empty():
		_checkpoint = {}
	sun_rig.snap_to(cp.get("az", level.sun_start_azimuth), cp.get("el", level.sun_start_elevation))

	# 2. Place Dracula on the start marker
	var start_pos := level.start.global_position if level.start else Vector3.ZERO
	var start_rot := level.start.global_rotation.y if level.start else 0.0
	dracula.place_at(cp.get("pos", start_pos), cp.get("yaw", start_rot))
	dracula.reset_physics_interpolation()
	_apply_control_settings()

	# 3. Configure camera overrides and follow
	run_camera.hud = hud
	run_camera.center_x = level.center_x()
	if level:
		run_camera.level_bounds = level.get_level_bounds()
	run_camera.apply_level_overrides(level.camera_pitch, level.camera_distance, level.camera_height)
	if level.is_sunrise():   # he stands higher on the screen: the light behind him must be seen
		run_camera.base_anchor_y = sunrise_anchor_y
		run_camera.rail_lead_screen = 0.0
	run_camera.set_level_layout(level.camera_rail, level.building_boxes(), level.get_level_bounds())
	run_camera.set_occluders(level.building_meshes())
	run_camera.follow(dracula)
	run_camera.reset_physics_interpolation()

	if hud:
		var safe := hud.get_node_or_null("SafeArea") as SafeAreaMargin
		if safe:
			safe.apply()

	# 4. Await physics frames so all static bodies are registered in the physics space
	_log("awaiting physics frames...")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return

	# 5. Build shade grid
	var t0 := Time.get_ticks_msec()
	_log("grid.setup starting...")
	grid.setup(sun_rig, level.azimuth_min, level.azimuth_max, level.elevation_min, level.elevation_max)
	_log("grid ready in %d ms (cells=%d, var=%d)" % [
		Time.get_ticks_msec() - t0, grid.cell_count(), grid.variable_cell_count()
	])
	if _logger:
		_logger.info("ShadowRun: grid ready", {"cells": grid.cell_count(), "variable": grid.variable_cell_count(),
			"ms": Time.get_ticks_msec() - t0})

	# 6. Start safety: Dracula starts in deep shade (no sunny edge next to him), the same spot
	#    LevelSolver plans from. A checkpoint restore keeps its saved spot.
	var start_cell := grid.cell_at(dracula.global_position)
	if cp.is_empty() and not grid.is_deep_shade(start_cell):
		var safe_cell := grid.nearest_deep_shade(start_cell)
		if safe_cell.x < 0:
			safe_cell = grid.nearest_walkable(start_cell, 3)
		_log("Start %s is not in deep shade: Dracula starts at %s" % [str(start_cell), str(safe_cell)])
		if grid.in_bounds(safe_cell) and grid.is_walkable(safe_cell):
			var safe_pos := grid.cell_center(safe_cell)
			dracula.place_at(safe_pos, level.start.global_rotation.y)
			dracula.reset_physics_interpolation()
			_log("Snapped Dracula to safe shaded cell %s at %s" % [str(safe_cell), str(safe_pos)])

	if not cp.is_empty():
		_clock = cp.clock            # villagers go back to their patrol times after _setup_stealth()
		_sun_turns = cp.turns + 1    # going back costs the turn that went wrong
		_was_seen = cp.get("seen", false)   # and what went wrong still counts for the goals (retry_from_checkpoint())
		_worst_burn = cp.get("burn", 0.0)
		_log("restored checkpoint: %s" % str(cp))

	# 7. Wire signals
	sensor.setup(dracula.get_sample_points(), sun_rig)
	if level.is_sunrise():
		_light_edge = level.sunrise_hills.y + level.sunrise_hills.x / tan(deg_to_rad(level.sun_start_elevation))
		sensor.ray_length = _light_edge - level.sunrise_hills.y + level.sunrise_hills.x   # as far as the hills
	sensor.exposure_changed.connect(_on_exposure_changed)
	sensor.burned_out.connect(_on_burned_out)
	sensor.reset()
	sun_rig.guard = _sun_is_safe if sun_guard_enabled and not level.auto_sun else Callable()
	sun_rig.sun_moved.connect(_on_sun_moved)
	sun_rig.settled.connect(_on_sun_settled)
	sun_rig.guard_blocked.connect(_on_guard_blocked)
	grid.shade_updated.connect(_refresh_region)
	level.goal.reached.connect(_on_goal_reached)
	level.goal.refused.connect(_show_locked)
	dracula.arrived.connect(_refresh_region)
	dracula.arrived.connect(_on_dracula_arrived)
	_setup_stealth()
	if not cp.is_empty():
		var times: Array = cp.get("villagers", [])
		for i in mini(times.size(), _villagers.size()):
			_villagers[i].skip_to(times[i])
		var found: Array = cp.get("keys", [])
		for i in mini(found.size(), _keys.size()):
			if found[i]:
				_keys[i].restore_found()
		_count_keys()
		found = cp.get("bats", [])
		for i in mini(found.size(), _bats.size()):
			if found[i]:
				_bats[i].restore_found()
		found = cp.get("drops", [])
		for i in mini(found.size(), _drops.size()):
			if found[i]:
				_drops[i].restore_found()
	hud.set_drops(_count_drops(), _drops.size())
	dracula.death_finished.connect(_on_death_finished)
	hud.bind_sun(sun_rig)
	hud.set_level_title(level.level_title, level.level_number)
	hud.set_sun_locked(level.auto_sun or not level.sun_steerable, level.auto_sun and not level.is_sunrise())   # no chained seal before the sun is taught
	hud.show_sun_turns(not level.auto_sun and level.sun_steerable)
	hud.set_sun_turns(_sun_turns, level.par_sun_turns)
	if level.auto_sun and not level.is_sunrise():
		hud.set_sun_countdown(level.auto_sun_hold_time + level.auto_sun_first_hold_bonus, false)
	hud.pause_requested.connect(request_pause)
	hud.debug_toggle_requested.connect(debug_overlay.toggle)
	hud.sun_drag_started.connect(_on_sun_drag_started)
	hud.sun_drag_ended.connect(_on_sun_drag_ended)
	hud.hide_pressed.connect(press_hide_button)
	hud.fly_pressed.connect(press_fly_button)
	dracula.burn_ring.set_instance_shader_parameter("half_mark", 1.0 if _goals.has(LevelCatalogEntry.Goal.RING_UNDER_HALF) else 0.0)
	debug_overlay.setup(grid, sensor, sun_rig, dracula, self)
	_bus.game_started.connect(_on_game_started)
	if _bus.has_signal("game_resumed") and not _bus.game_resumed.is_connected(_on_game_resumed):
		_bus.game_resumed.connect(_on_game_resumed)
	if _game.state != GameManager.State.IDLE:
		_game.reset()
	_refresh_region()
	_share_haze(run_camera.get_world_3d().environment)
	await _warm_up_flight()
	if not is_inside_tree():
		return
	# Hint / tutorial play once per level (saved), never again on Retry or a replay.
	var seen_key := "seen_intro_" + (_entry_id if _entry_id != "" else str(level.level_number))
	var seen := _save != null and bool(_save.get_value(seen_key, false))
	_coach = TutorialCoach.new()
	add_child(_coach)
	var guided := not level.guide.is_empty() and not (_save != null and bool(_save.get_value(_guide_key(), false)))
	var help := _level_help() if _help_for == level.scene_file_path else null
	_coach.setup(self, level.guide if guided else PackedStringArray(), help, _checkpoint.get("help", 0))
	if guided or help:
		pass   # the coach teaches by doing instead of text
	elif not seen and not level.tutorial_steps.is_empty():
		hud.show_tutorial(level.tutorial_steps, level.tutorial_step_time)
	elif not seen and level.hint != "":
		hud.show_hint(level.hint, 5.0)
	if _save and not seen:
		_save.set_value(seen_key, true)
		_save.save_game()
	_show_act_card()

	# 8. Warm-up GPU shaders and particles behind loading curtain. A phone compiles a shader the
	# first time it is used: the ash material at the burn death froze it 0.7 s (measured on the phone).
	# So use them now for a few frames: him burning (its light needs shader versions of its own), the ash body
	# (burn height below his feet: he looks normal) and every death particle. Switching emitting on and off in
	# one frame draws nothing, so compiles nothing. WarmUpCheck fails when something is missing here.
	_log("warming up particles...")
	if feedback_fx_scene and _fx == null:
		_fx = feedback_fx_scene.instantiate() as FeedbackFX
		level.add_child(_fx)
		_fx.global_position = dracula.global_position
	if feedback_scene and _feedback == null:
		_feedback = feedback_scene.instantiate() as RunFeedback
		add_child(_feedback)
		_feedback.setup(level, dracula, sun_rig, sensor, _villagers, _audio, _haptics, _fx)
	var fx: Array[CPUParticles3D] = [dracula.smoke, dracula.embers, dracula.ash, dracula.bats, dracula.lone_bat]
	if _fx:
		fx.append_array(_fx.particles())
	fx = fx.filter(func(p: CPUParticles3D) -> bool: return p != null)
	for p in fx:
		p.emitting = true
	hud.warm_vignette()
	dracula.flight.warm_up(true)
	dracula.set_burn_state(100.0, 1.0)
	for k in 2:
		await get_tree().process_frame
	dracula.body_visual.start_ash()
	dracula.body_visual.set_ash_height(-1.0)
	# The Game Over panel's first draw (fonts, UI shaders) cost ~80 ms as each death ended: draw a
	# throwaway copy now, off the UI stack (no screen_opened), under the curtain.
	var warm_panel := game_over_panel.instantiate() as GameOverPanel if game_over_panel else null
	if warm_panel:
		warm_panel.inject_dependencies(_ui, _audio, _game)
		_ui.add_child(warm_panel)
		warm_panel.show_results(level.level_title, level.level_number, "sunlight")
	var warm_win := level_complete_panel.instantiate() as LevelCompletePanel if level_complete_panel else null
	if warm_win:
		warm_win.inject_dependencies(_ui, _audio, _game)
		_ui.add_child(warm_win)
		warm_win.show_result(level.level_title, level.level_number, true)
	for k in 3:
		await get_tree().process_frame
	dracula.set_burn_state(0.0, 0.0)
	await get_tree().process_frame   # the ash is also drawn once his flames are out
	dracula.body_visual.stop_ash()
	dracula.flight.warm_up(false)
	if warm_panel:
		warm_panel.queue_free()
	if warm_win:
		warm_win.queue_free()
	for p in fx:
		p.restart()   # clears the live particles ...
		p.emitting = false   # ... and spawns no more
	await get_tree().process_frame

	# 9. Signal readiness so SceneManager fades out curtain
	_log("level_ready emitting!")
	_is_level_ready = true
	level_ready.emit()
	start()

## Behind the curtain: draws the opening flight's views, so that a phone compiles what they show now and not
## in the flight, then lets the phone settle its frame rate on the widest one. Ends on Dracula: what is off
## screen isn't compiled, and his effects are warmed up next.
func _warm_up_flight() -> void:
	# One picture of the whole level from above: a shader has a version for each kind of mesh with no, one or more
	# lamps in reach, and one stood where the flight's few views miss it (level 15's well, a corner of level 8).
	run_camera.set_process(false)
	var fov := run_camera.fov
	var mid := run_camera.level_bounds.get_center()
	run_camera.fov = 130.0
	run_camera.global_position = Vector3(mid.x, 60.0, mid.y)   # low enough that the sun's shadows are drawn too
	run_camera.global_rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	for k in 2:
		await get_tree().process_frame
	run_camera.fov = fov
	run_camera.set_process(true)
	var flies := not _skips_intro() and level.goal != null and run_camera.level_bounds.has_area()
	if flies:
		run_camera.play_intro(level.goal.door_position() + Vector3.UP * 1.3, dracula.global_position)
		run_camera.set_process(false)   # posed by hand here; start() plays it
		for t: float in [0.0, 0.2, 0.7, 1.0, run_camera.intro_rise_share]:
			run_camera.show_flight_at(t)
			await get_tree().process_frame
		var compiled := -1
		for k in 30:   # until nothing new is compiled
			if compiled == _pipelines_compiled():
				break
			compiled = _pipelines_compiled()
			for n in 3:
				await get_tree().process_frame
	if _scaler and is_inside_tree():
		await _scaler.calibrate()
	if flies and is_inside_tree():
		run_camera.show_flight_at(1.0)

## painted_surface.gdshader draws the level's fog itself (cheaper on phones): give it the same settings.
func _share_haze(env: Environment) -> void:
	var c := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	RenderingServer.global_shader_parameter_set(&"haze_color", Vector4(c.r, c.g, c.b, env.fog_density if env.fog_enabled else 0.0))
	RenderingServer.global_shader_parameter_set(&"haze_range", Vector3(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve))

func _pipelines_compiled() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)

func _skips_intro() -> bool:
	return _skip_intro_for == level.scene_file_path or UiMotion.reduced

func start() -> void:
	_log("start() called -> entering INTRO")
	super.start()
	_game.start()

	# 10. Start Intro Sequence
	set_state(LevelState.INTRO)
	hud.show_title(tr("LEVEL %d") % level.level_number, title_time)
	if level.goal and run_camera:
		var on_intro_done := func() -> void:
			_log("intro finished -> entering PLAYING")
			set_state(LevelState.PLAYING)
		run_camera.intro_finished.connect(on_intro_done, CONNECT_ONE_SHOT)
		run_camera.play_intro(level.goal.door_position() + Vector3.UP * 1.3, dracula.global_position, _save, _entry_id if _entry_id != "" else str(level.level_number))
		if _skips_intro():
			_skip_intro_for = ""
			run_camera.skip_intro(true)
		else:
			hud.keep_title_above(run_camera.unproject_position(level.goal.door_position() + Vector3.UP * 3.15).y)   # the red gem over the door
	else:
		_log("no goal or camera -> entering PLAYING directly")
		set_state(LevelState.PLAYING)

func _on_game_started() -> void:
	_log("_on_game_started received from GameBus")
	if state == LevelState.LOADING or state == LevelState.INTRO:
		return
	set_state(LevelState.PLAYING)

func _on_game_resumed() -> void:
	if state == LevelState.PAUSED:
		set_state(LevelState.PLAYING)

func _physics_process(delta: float) -> void:
	if state != LevelState.PLAYING or not _running:
		return
	_clock += delta

	# Process queued touch events buffered from _unhandled_input (User Addition 4)
	if not _queued_touch_events.is_empty():
		var touch_batch := _queued_touch_events.duplicate()
		_queued_touch_events.clear()
		for ev in touch_batch:
			match ev.get("type"):
				"DOWN":
					_on_finger(ev.index, ev.pos, true)
				"UP":
					if ev.index == _finger:
						_on_finger(ev.index, ev.pos, false)

	# Exposure grace period at level start suppresses early sun burn
	if _exposure_grace_timer > 0.0:
		_exposure_grace_timer -= delta
		if sensor:
			sensor.reset()

	_update_bite(delta)
	dracula.set_burn_state(sensor.exposure, sensor.exposure_fraction)
	if level.is_sunrise():
		_step_sunrise(delta)
	elif level.auto_sun:
		_step_auto_sun(delta)
	if _finger == NO_FINGER:
		return
	if not _move_dragging:
		if _clock - _finger_time >= drag_start_time:
			_begin_move_drag()
		return
	_repath_wait -= delta
	if _repath_wait <= 0.0:
		_repath_wait = 1.0 / maxf(1.0, drag_repath_rate)
		_drag_update()

func _process(delta: float) -> void:
	if state != LevelState.PLAYING or not _running:
		return
	_track_sun_rest(delta)
	hud.set_hide_button(2 if _hidden_spot else (1 if near_hide_spot() else 0), ceili(_hidden_spot.time_left()) if _hidden_spot else 0)
	_update_fly(delta)
	_key_drag()
	if not _move_dragging or _finger == NO_FINGER:
		return
	_update_drag_target()

func _update_drag_target() -> void:
	if not _move_dragging or not is_instance_valid(level) or level.grid == null:
		return

	# Aim ahead of him along the push (camera has no yaw: screen right = +x, down = +z).
	var raw_target := dracula.global_position
	var push := _key_push() if _finger == KEY_FINGER else _move_stick().follow(_finger_pos)
	if push != Vector2.ZERO:
		dracula.set_cruise_speed(dracula.speed_for_push(push.length(), stick_run_push))
		raw_target += Vector3(push.x, 0.0, push.y).normalized() * lerpf(stick_reach.x, stick_reach.y, push.length())

	# Over sunlight or unreachable ground: clamp to the edge of his own shade.
	var grid := level.grid
	var target_cell := grid.cell_at(raw_target)
	var from_cell := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	var labels := grid.walk_labels_near(from_cell)
	var my_label := labels[grid.index_of(from_cell)] if grid.in_bounds(from_cell) else -1
	var is_in_my_shade := grid.in_bounds(target_cell) and grid.is_walkable(target_cell) and (labels[grid.index_of(target_cell)] == my_label)

	var target := raw_target
	if not is_in_my_shade and my_label >= 0:
		var key := Vector4i(target_cell.x, target_cell.y, my_label, grid.shade_version * 4096 + (from_cell.x / 5) * 64 + from_cell.y / 5)   # labels are per window
		if key != _nearest_key:
			_nearest_key = key
			_nearest_cell = grid.nearest_with_label(target_cell, labels, my_label, edge_penalty)
		var dest_cell := _nearest_cell
		if grid.in_bounds(dest_cell):
			var c_center := grid.cell_center(dest_cell)
			var half := grid.cell_size * 0.45
			target.x = clampf(raw_target.x, c_center.x - half, c_center.x + half)
			target.z = clampf(raw_target.z, c_center.z - half, c_center.z + half)
			target.y = c_center.y
		if _feedback and push != Vector2.ZERO and not dracula.is_moving():
			_feedback.at_edge(push)

	_drag_world_pos = target

# ── Sun ───────────────────────────────────────────────────────────────────

## Exposure guard: would Dracula's footprint still be fully shaded with the sun at `dir`?
func _sun_is_safe(dir: Vector3) -> bool:
	if not _running or not dracula.is_active() or (_hidden_spot != null and _hidden_spot.shields_sun):
		return true   # hidden: the sun can't reach him
	var space := dracula.get_world_3d().direct_space_state
	for p in dracula.get_sample_points():
		if not ShadowSensor.is_point_shaded(space, _ray_query, p.global_position, dir, sensor.ray_length, sensor.caster_mask):
			return false
	return true

## True when taps and scripted moves may be planned on the shade grid (the move stick never waits). Normally the sun must be at rest and
## the shade exact; on auto-sun levels the player keeps moving while the sun sweeps, using
## the shade as it is being updated (about 10 times a second).
func _shade_ready() -> bool:
	return level.auto_sun or (sun_rig.is_settled() and not level.grid.is_busy())

## Auto-sun levels: steer the sun along the level's schedule (ShadowLevel.auto_sun_state).
func _step_auto_sun(delta: float) -> void:
	_auto_sun_clock += delta
	var st := level.auto_sun_state(_auto_sun_clock)
	var angle: Vector2 = st.angle
	if absf(angle.x - sun_rig.target_azimuth) > 0.001 or absf(angle.y - sun_rig.target_elevation) > 0.001:
		sun_rig.set_target(angle.x, angle.y)
	hud.set_sun_countdown(st.time_left, st.moving)

## Sunrise run: the sun climbs so that the light comes up the road behind him.
func _step_sunrise(delta: float) -> void:
	_auto_sun_clock += delta
	if _auto_sun_clock < sunrise_wait:
		return
	_light_edge -= maxf((_light_edge - dracula.global_position.z) * sunrise_chase, sunrise_creep) * delta
	sun_rig.set_target(level.sun_start_azimuth, level.sunrise_elevation(_light_edge))

## Schedule time on an auto-sun level (s since PLAYING started) and the current phase.
func auto_sun_state() -> Dictionary:
	return level.auto_sun_state(_auto_sun_clock)

func _on_sun_moved(_az: float, _el: float) -> void:
	if level and level.grid.cols > 0:
		level.grid.request_refresh()

func _on_sun_settled() -> void:
	# Exact walkable area once the sun is at rest (a fast pass over a few frames);
	# moves and hide taps wait for it via _try_pending and shade_updated.
	level.grid.refresh_soon()

func _load_sun_mode() -> SunInput.Mode:
	if _save == null:
		return default_sun_mode
	return SunInput.mode_from_key(str(_save.get_value(SunInput.SUN_MODE_KEY, SunInput.MODE_KEYS[default_sun_mode])), default_sun_mode)

## Shows the chosen control, re-frames the camera for that play view.
func _apply_sun_mode(mode: SunInput.Mode) -> void:
	_sun_mode = mode
	if hud and is_instance_valid(hud):
		hud.set_sun_mode(mode)
	if run_camera and is_instance_valid(run_camera):
		run_camera.distance = camera_distance_joystick if mode == SunInput.Mode.JOYSTICK else camera_distance_slider

## The saved settings that place the controls: at level start, and at once when changed in Settings.
func _apply_control_settings() -> void:
	_apply_sun_mode(_load_sun_mode())
	hud.set_swapped(_save != null and bool(_save.get_value(SettingsPanel.SWAP_SIDES_KEY, false)))
	if _coach:
		_coach.controls_changed()

func get_sun_mode() -> SunInput.Mode:
	return _sun_mode

func _on_guard_blocked() -> void:
	# A held joystick pushes into the guard every frame: flinch / flash at most every 0.4 s.
	if _clock - _last_block_time < 0.4:
		return
	_last_block_time = _clock
	dracula.play_flinch()
	hud.play_sun_blocked()

func _on_sun_drag_started() -> void:
	_sun_dragging = true
	if _feedback:
		_feedback.hold_sun(true)
	_turn_from = Vector2(sun_rig.target_azimuth, sun_rig.target_elevation)
	if _rest_angle == Vector2.INF:
		_rest_angle = _turn_from
	_still_angle = _turn_from
	_still_time = 0.0
	if state == LevelState.PLAYING and not level.auto_sun and _hidden_spot == null 			and sensor.exposure_fraction == 0.0 and not dracula.is_dead_or_dying() \
			and not dracula.is_hidden():
		_checkpoint = {"scene": level.scene_file_path, "pos": dracula.global_position, "yaw": dracula.global_rotation.y,
			"az": _turn_from.x, "el": _turn_from.y, "clock": _clock, "turns": _sun_turns, "help": _coach.help_step if _coach else 0,
			"keys": _keys.map(func(s: CryptKey) -> bool: return s.is_collected),
			"bats": _bats.map(func(b: LostBat) -> bool: return b.is_collected),
			"drops": _drops.map(func(d: BloodDrop) -> bool: return d.is_collected),
			"villagers": _villagers.map(func(v: VillagerController) -> float: return v.timeline_time())}
	if run_camera:
		run_camera.set_planning_active(true)
	if not _move_dragging:
		dracula.stop_at_next_waypoint()   # a walk to a hiding spot waits; the stick keeps leading him

func _on_sun_drag_ended() -> void:
	_sun_dragging = false
	if _feedback:
		_feedback.hold_sun(false)
	if state == LevelState.PLAYING:
		_count_turn_at(Vector2(sun_rig.target_azimuth, sun_rig.target_elevation))   # letting go is a rest
	if run_camera:
		run_camera.set_planning_active(false)
	_drag_dest = Vector2i(-1, -1)     # a move-drag still held resumes once shade is exact
	if level and level.grid:
		level.grid.refresh_soon()
	if sun_rig.is_settled():
		_on_sun_settled()

## While the thumb holds the sun: a target that stays still for turn_rest_time is a rest.
func _track_sun_rest(delta: float) -> void:
	if not _sun_dragging:
		return
	var at := Vector2(sun_rig.target_azimuth, sun_rig.target_elevation)
	if at.distance_to(_still_angle) > 0.3:
		_still_angle = at
		_still_time = 0.0
		return
	_still_time += delta
	if _still_time >= turn_rest_time:
		_count_turn_at(at)

## The sun rests at `at`: one turn if that is far enough from the last counted rest.
func _count_turn_at(at: Vector2) -> void:
	if level.auto_sun or _rest_angle == Vector2.INF:
		return
	var moved := (at - _rest_angle).abs()
	if maxf(moved.x, moved.y) <= turn_min_degrees:
		return   # back where it was, or a nudge: free (nudges add up, the anchor stays)
	_rest_angle = at
	_sun_turns += 1
	hud.set_sun_turns(_sun_turns, level.par_sun_turns)

# ── Move stick and hide taps ──────────────────────────────────────────────
# Touches that start on the sun joystick are consumed by SunJoystick in _input() and never
# arrive here, so the sun and Dracula never steal each other's touches. One finger
# leads Dracula, also while the other turns the sun; extra fingers in the play view are ignored.

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_run"):
		request_pause()
		get_viewport().set_input_as_handled()
		return
	# Ignore mouse<->touch emulation duplicates so one finger is one touch.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	# Intro intercept: any tap/click skips the intro and blends smoothly to start pose
	if state == LevelState.INTRO or (run_camera and run_camera.is_intro_playing()):
		if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or \
		   (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
			_log("Input intercepted during INTRO -> skip_intro")
			if run_camera and run_camera.is_intro_playing():
				run_camera.skip_intro()
			else:
				set_state(LevelState.PLAYING)
			get_viewport().set_input_as_handled()
		return

	if state != LevelState.PLAYING or not _running or _finished:
		return

	# Desktop mouse wheel zoom
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if run_camera:
				run_camera.zoom_delta(-0.6)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if run_camera:
				run_camera.zoom_delta(0.6)
			get_viewport().set_input_as_handled()
			return
	# Multi-touch ScreenTouch & ScreenDrag
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if not hud.is_in_play_view(st.position) or _move_dragging:
				return   # a thumb beside the dial must not end the run
			_touches[st.index] = st.position
			if _touches.size() >= 2:
				_cancel_move_drag()
				var keys: Array = _touches.keys()
				var p1: Vector2 = _touches[keys[0]]
				var p2: Vector2 = _touches[keys[1]]
				_last_pinch_dist = p1.distance_to(p2)
				get_viewport().set_input_as_handled()
				return
			elif _touches.size() == 1:
				_last_pinch_dist = -1.0
				_queue_touch_event("DOWN", st.index, st.position)
				get_viewport().set_input_as_handled()
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_last_pinch_dist = -1.0
			_queue_touch_event("UP", st.index, st.position)
			get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var keys: Array = _touches.keys()
			var p1: Vector2 = _touches[keys[0]]
			var p2: Vector2 = _touches[keys[1]]
			var cur_dist := p1.distance_to(p2)
			if _last_pinch_dist > 0.0 and run_camera:
				var pinch_delta := (_last_pinch_dist - cur_dist) * 0.015
				run_camera.zoom_delta(pinch_delta)
			_last_pinch_dist = cur_dist
			get_viewport().set_input_as_handled()
			return
		elif _touches.size() <= 1 and sd.index == _finger:
			_finger_pos = sd.position
			if not _move_dragging and _finger_pos.distance_to(_finger_start) > drag_start_distance:
				_begin_move_drag()
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if hud.is_in_play_view(mb.position):
				_queue_touch_event("DOWN", -1, mb.position)
				get_viewport().set_input_as_handled()
		else:
			_queue_touch_event("UP", -1, mb.position)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _finger == -1:
		_finger_pos = (event as InputEventMouseMotion).position
		if not _move_dragging and _finger_pos.distance_to(_finger_start) > drag_start_distance:
			_begin_move_drag()
		get_viewport().set_input_as_handled()

func _on_finger(index: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		if _finger != NO_FINGER or not hud.is_in_play_view(pos):
			return
		_finger = index
		_finger_start = pos
		_finger_pos = pos
		_finger_time = _clock
		_move_dragging = false
		get_viewport().set_input_as_handled()
		return
	if index != _finger:
		return
	_finger = NO_FINGER
	get_viewport().set_input_as_handled()
	if _move_dragging:
		_end_move_drag()
	else:
		handle_tap(pos)

## A tap at a viewport position: hides him in the hiding spot there, if any. Moving is the
## stick's job. Public so tests can drive it.
func handle_tap(viewport_pos: Vector2) -> void:
	if _sun_dragging or not hud.is_in_play_view(viewport_pos):
		return
	var spot := pick_hide_spot(viewport_pos)
	if spot:
		go_hide(spot)

## Test hooks: the same press / move / release path a finger takes (synthetic touch index, so a real mouse never interferes).
func begin_drag_at(viewport_pos: Vector2) -> void:
	_on_finger(SunInput.TEST_TOUCH, viewport_pos, true)
	if _finger == SunInput.TEST_TOUCH:
		_begin_move_drag()

func drag_to(viewport_pos: Vector2) -> void:
	if _finger != NO_FINGER:
		_finger_pos = viewport_pos
		_update_drag_target()

func end_drag_at(viewport_pos: Vector2) -> void:
	if _finger != NO_FINGER:
		_on_finger(_finger, viewport_pos, false)

func is_move_dragging() -> bool:
	return _move_dragging

func _begin_move_drag() -> void:
	_hide_target = null
	if _hidden_spot:
		if not _can_leave_hiding():
			_cancel_move_drag()
			dracula.play_no_cue()
			return
		_leave_hide()
	_move_dragging = true
	_drag_dest = Vector2i(-1, -1)
	_cross_since = -1.0
	_drag_world_pos = dracula.global_position   # no jump toward the finger: the push decides
	dracula.set_drag_state(true, false)
	_repath_wait = 1.0 / maxf(1.0, drag_repath_rate)
	if _finger != KEY_FINGER:
		_move_stick().show_at(_finger_start)
	_update_drag_target()
	_drag_update()

## One drag re-path: lead Dracula toward the cell the stick points at, staying in his
## connected shade. Over sun / walls / other shade he heads for the nearest cell of his
## own shade region and waits there; from there he may cross (_cross_sun()).
func _drag_update() -> void:
	if dracula.is_busy() or dracula.is_hidden():
		_drag_dest = Vector2i(-1, -1)   # a thumb held through the bite or the flight starts a new walk after it
		return
	# The sun may be turning under the other thumb: he uses the shade as it is being updated.
	if dracula.is_moving() and dracula.has_pending_hop():
		return   # never re-route mid-hop
	if stick_push() == Vector2.ZERO:
		if dracula.is_moving() and not dracula.has_pending_hop():
			dracula.stop_soon()   # stick centred: ease to a stop
		_drag_dest = Vector2i(-1, -1)
		return
	if _cross_sun(stick_push()):
		return
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	if not grid.in_bounds(from):
		return
	var labels := grid.walk_labels_near(from)
	var mine := labels[grid.index_of(from)]
	var target := grid.cell_at(_drag_world_pos)
	var target_label := labels[grid.index_of(target)] if grid.in_bounds(target) else -1
	var dest := grid.nearest_with_label(target, labels, mine, edge_penalty)
	var snapped := target_label != mine

	dracula.set_drag_state(true, snapped)   # snapped = he will wait at a shadow edge

	if not grid.in_bounds(dest):
		return
	if dest == _drag_dest:
		return   # same spot: re-walking it would only restart his path
	# Slow drag over sun: the edge cell he waits on flips between neighbours as the finger creeps;
	# ignore one-cell changes so he holds still instead of turning back and forth. Standing still,
	# a one-cell nudge right beside him is ignored too (no tiny turn-and-step).
	if grid.in_bounds(_drag_dest) and absi(dest.x - _drag_dest.x) <= 1 and absi(dest.y - _drag_dest.y) <= 1 			and (snapped or (not dracula.is_moving() and absi(dest.x - from.x) <= 1 and absi(dest.y - from.y) <= 1)):
		return
	_drag_dest = dest
	if dest == from and not dracula.is_moving():
		return
	_walk_cells(from, dest, false, stick_push().length() >= stick_run_push)

## Standing at the edge of his shade with the stick still pointing on, he crosses a strip of sun to the shade behind it:
## he hops a narrow one; a wide one he runs over, if the stick is pushed all the way.
func _cross_sun(push: Vector2) -> bool:
	var strip := _strip_ahead(push) if not dracula.is_moving() else PackedVector3Array()
	var wide := not strip.is_empty() and strip[0].distance_to(strip[1]) > dracula.longest_hop
	if strip.is_empty() or (wide and push.length() < stick_run_push):
		_cross_since = -1.0
		return false
	if _cross_since < 0.0:
		_cross_since = _clock
	if _clock - _cross_since < (run_over_hold_time if wide else drag_hop_hold_time):
		return false   # he goes on along the edge
	_cross_since = -1.0
	_drag_dest = Vector2i(-1, -1)
	var hops: Array[bool] = [false, true]
	if strip[0].distance_to(dracula.global_position) < 0.3:   # already at the edge
		strip = strip.slice(1)
		hops = [true]
	dracula.follow_path(strip, hops, wide)
	if run_camera:
		run_camera.notify_dracula_moving()
	return true

## Where a strip of sun begins and where he lands behind it: near him in the direction of the push (landing a little beside it if need be),
## at most `reach` from shaded cell to shaded cell (a hop: as LevelSolver counts), nothing solid in it. Empty = none.
func _strip_ahead(push: Vector2, reach: float = level.grid.max_hop_distance) -> PackedVector3Array:
	var grid := level.grid
	var here := dracula.global_position
	var step := grid.cell_size * 0.25
	for turn: float in [0.0, 0.1, -0.1, 0.2, -0.2, 0.3, -0.3]:
		var dir := Vector3(push.x, 0.0, push.y).normalized().rotated(Vector3.UP, turn)
		var lit := 0.0
		var k := 0.0
		while k < reach + EDGE_REACH:
			k += step
			var c := grid.cell_at(here + dir * k)
			if lit == 0.0 and turn == 0.0 and (k > EDGE_REACH or grid.is_solid(c)):
				return PackedVector3Array()   # his shade goes on that way, or it is a wall: nothing to cross
			if not grid.in_bounds(c) or grid.is_solid(c):
				break
			if not grid.is_walkable(c):
				if lit == 0.0:
					lit = k
				if lit > EDGE_REACH or k - lit + grid.cell_size > reach + 0.05:
					break
			elif lit > 0.0:
				var land := here + dir * (k + grid.cell_size)   # a step inside, if there is one
				if not grid.is_walkable(grid.cell_at(land)):
					land = grid.cell_center(c)
				land.y = grid.cell_center(c).y
				return PackedVector3Array([here + dir * (lit - step), land])
	return PackedVector3Array()

func _can_walk_to(at: Vector3) -> bool:
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	var labels := grid.walk_labels_near(from)
	return labels[grid.index_of(grid.cell_at(at))] == labels[grid.index_of(from)]

## Where the Fly button would take him: over the sun in front of him to shade he can neither hop nor walk to. He has to stand at its edge. INF = nowhere.
func _fly_spot() -> Vector3:
	if dracula.is_busy() or dracula.is_moving() or dracula.is_hidden():
		return Vector3.INF
	for turn: float in [0.0, 0.6, -0.6]:   # each look covers 0.3 to both sides
		var strip := _strip_ahead(dracula.facing().rotated(turn), flight_reach)
		if strip.is_empty() or strip[0].distance_to(strip[1]) <= dracula.longest_hop:
			continue
		var land := strip[1]
		var on := Vector3(strip[1].x - strip[0].x, 0.0, strip[1].z - strip[0].z).normalized() * level.grid.cell_size
		for k in 4:   # on the tip of a shadow only his feet are in it: further in
			if not level.grid.is_walkable(level.grid.cell_at(land)):
				break
			if sensor.is_safe_at(land, dracula.global_position) and not _can_walk_to(land):
				return land
			land += on
	return Vector3.INF

## Five times a second: the ring on the ground and the button say whether he can fly from here.
func _update_fly(delta: float) -> void:
	_fly_wait -= delta
	if not dracula.flight.is_ready or _fly_wait > 0.0:
		return
	_fly_wait = 0.2
	dracula.flight.show_landing(_fly_spot())
	hud.set_fly_button(2 if dracula.flight.spot.is_finite() else 1)

func press_fly_button() -> void:
	if not _running or _finished or not dracula.flight.is_ready:
		return
	var land := _fly_spot()
	if not land.is_finite():
		dracula.play_no_cue()
		hud.show_hint(tr("Walk up to the sun first.\nA ring shows where he can land."))
		return
	dracula.flight.is_ready = false
	hud.set_fly_button(0)
	dracula.flight.show_landing(Vector3.INF)
	_drag_dest = Vector2i(-1, -1)
	_fly_to(land)

## Over the sun as bats: neither the sun nor a guard can reach him on the way.
func _fly_to(land: Vector3) -> void:
	sensor.shielded = true
	for v in _villagers:
		v.set_target_hidden(true)
	if _feedback:
		_feedback.flew()
	if _save:
		_save.set_value(TutorialCoach.FLOWN_KEY, true)
	dracula.fly_to(land, func() -> void:
		sensor.shielded = false
		for v in _villagers:
			v.set_target_hidden(false))
	if run_camera:
		run_camera.notify_dracula_moving()

func _end_move_drag() -> void:
	_move_dragging = false
	dracula.set_drag_state(false, false)
	if _stick_node:
		_stick_node.hide_stick()
	if not dracula.has_pending_hop():
		dracula.stop_soon()   # let go: he eases to a stop where he is

func _cancel_move_drag() -> void:
	_finger = NO_FINGER
	_queued_touch_events.clear()
	dracula.set_drag_state(false, false)
	if _stick_node:
		_stick_node.hide_stick()
	_move_dragging = false

## A* from → to and hand the path to Dracula. Returns false when there is no route.
func _walk_cells(from: Vector2i, to: Vector2i, allow_hops: bool, run: bool) -> bool:
	var grid := level.grid
	var path := grid.find_path(from, to, allow_hops)
	if path.is_empty():
		return false
	var cells: Array[Vector2i] = path.cells
	var hops: Array[bool] = path.hops
	if cells.is_empty():
		cells = [to]
		hops = [false]
	_raw_path_points = PackedVector3Array()
	for c in cells:
		_raw_path_points.append(grid.cell_center(c))
	var smoothed := grid.smooth_path(dracula.global_position, cells, hops)
	_path_points = smoothed.points
	dracula.follow_path(_path_points, smoothed.hops, run)
	if stick_push() != Vector2.ZERO:
		dracula.set_cruise_speed(dracula.speed_for_push(stick_push().length(), stick_run_push))
	if run_camera:
		run_camera.notify_dracula_moving()
	return true

## Walk to a world point if a shaded route exists. Scripted moves only (tests replaying a
## solver plan): the player moves with the stick.
func move_to(world: Vector3) -> void:
	if not _running or _finished or _sun_dragging:
		return
	if not _shade_ready():
		_pending_move = world   # shade still updating: answer as soon as it is exact
		_pending_hide = null
		return
	_hide_target = null
	var grid := level.grid
	var target := grid.cell_at(world)
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	if not grid.in_bounds(from) or not grid.is_walkable(target):
		dracula.play_no_cue()
		return
	if target == from and _hidden_spot == null and not dracula.is_moving():
		return
	if target != from and grid.find_path(from, target, true).is_empty():
		dracula.play_no_cue()
		return
	_leave_hide()
	_walk_cells(from, target, true, false)

## True when nothing is pending: no finger down, Dracula still, no queued move, sun at rest, shade exact.
func is_idle() -> bool:
	return _finger == NO_FINGER and not dracula.is_moving() and _pending_move == null \
		and sun_rig.is_settled() and not level.grid.is_busy()

func current_path() -> PackedVector3Array:
	return _path_points if dracula.is_moving() else PackedVector3Array()

func raw_path() -> PackedVector3Array:
	return _raw_path_points if dracula.is_moving() else PackedVector3Array()

func _try_pending() -> void:
	if not _shade_ready():
		return
	if _pending_hide:
		var spot := _pending_hide
		_pending_hide = null
		go_hide(spot)
		return
	if _pending_move == null:
		return
	var w: Vector3 = _pending_move
	_pending_move = null
	move_to(w)

# ── Stealth: villagers and hiding spots ───────────────────────────────────

func _setup_stealth() -> void:
	_villagers.clear()
	_hide_spots.clear()
	_bats.clear()
	_drops.clear()
	_keys.clear()
	var watched: Array[Node3D] = [level.goal]   # what the camera looks out for
	for node in level.find_children("*", "Node3D", true, false):
		if not (node as Node3D).is_visible_in_tree():
			continue   # hidden in the editor = not part of the level
		if node is VillagerController or node is SunGate or node is CryptKey:
			watched.append(node)
		if node is VillagerController:
			var v := node as VillagerController
			v.setup(dracula, level.grid, sensor, _bus)
			v.caught.connect(_on_caught)
			v.state_changed.connect(_on_villager_state)
			_villagers.append(v)
			level.grid.add_moving_caster(v)   # his shadow is shade Dracula can walk in
		elif node is SunGate:
			(node as SunGate).setup(level.grid, sun_rig)
			(node as SunGate).opened_changed.connect(_on_gate_changed.bind(node))
		elif node is CryptKey:   # before LostBat: a key is one too
			_keys.append(node as CryptKey)
			(node as CryptKey).collected.connect(_on_key_found.bind(node))
		elif node is BloodDrop:   # and so is a drop
			_drops.append(node as BloodDrop)
			(node as BloodDrop).collected.connect(_on_drop_found.bind(node))
		elif node is LostBat:
			_bats.append(node as LostBat)
		elif node is HideSpot:
			var spot := node as HideSpot
			spot.expired.connect(_on_hide_expired.bind(spot))
			_hide_spots.append(spot)
	run_camera.set_watched(watched)
	hud.set_keys(_keys.size() - _count_keys(), _keys.size())
	_log("stealth: %d villagers, %d hiding spots" % [_villagers.size(), _hide_spots.size()])

## Saved when the level is first completed: its guide (TutorialCoach) is over.
func _guide_key() -> String:
	return "guide_done_" + (_entry_id if _entry_id != "" else str(level.level_number))

func _count_keys() -> int:
	var left := _keys.filter(func(s: CryptKey) -> bool: return not s.is_collected).size()
	level.goal.keys_left = left
	return left

func _on_key_found(key: CryptKey) -> void:
	if _haptics:
		_haptics.medium()
	if _fx:
		_fx.sparkle_at(key.global_position)
	run_camera.shake(key_shake.x, key_shake.y)
	if _audio:
		_audio.play_sfx(key_sfx)
	var left := _count_keys()
	hud.fly_key(run_camera.unproject_position(key.global_position + Vector3.UP), _keys.size() - left, _keys.size())
	if left > 0:
		hud.show_hint(tr("You found a key! %d left.") % level.goal.keys_left)
	else:
		hud.show_hint(tr("You found the key! The crypt is open."))

func _count_drops() -> int:
	return _drops.filter(func(d: BloodDrop) -> bool: return d.is_collected).size()

func _on_drop_found(drop: BloodDrop) -> void:
	var found := _count_drops()
	if _fx:
		_fx.sparkle_at(drop.global_position)
	if _feedback:
		_feedback.drop(found - 1)
	hud.fly_drop(run_camera.unproject_position(drop.visual.global_position), found, _drops.size())

## A sun gate opened or shut: dust where the bars move, a shake and a buzz, its crystal pops.
func _on_gate_changed(open: bool, gate: SunGate) -> void:
	if state != LevelState.PLAYING:
		return   # setup / checkpoint restore: no fanfare
	if _fx:
		_fx.dust_at(gate.global_position, gate.width, gate.global_rotation.y)
	if open:
		run_camera.shake(gate_shake.x, gate_shake.y)
		var tw := gate.crystal.create_tween()
		gate.crystal.scale = Vector3.ONE * 1.45
		tw.tween_property(gate.crystal, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _haptics and open:
		_haptics.medium()
	elif _haptics:
		_haptics.light()
	if _audio:
		_audio.play_sfx(gate_open_sfx if open else gate_close_sfx)

## A guard went from looking to "!": red screen edge, a small shake, a buzz (once per alert_cooldown).
func _on_villager_state(_v: VillagerController, s: VillagerController.State) -> void:
	if s != VillagerController.State.ALERT or state != LevelState.PLAYING:
		return
	_was_seen = true
	if _clock - _last_alert_time < alert_cooldown:
		return
	_last_alert_time = _clock
	hud.flash_alert()
	run_camera.shake(alert_shake.x, alert_shake.y)
	if _haptics:
		_haptics.medium()
	if _audio:
		_audio.play_sfx(alert_sfx)

func _show_locked() -> void:
	var n := level.goal.keys_left
	hud.show_hint(tr("The door is locked. Find the key.") if n == 1 else tr("The door is locked. Find %d keys.") % n)
	var door := level.goal.door_position()
	dracula.try_door(level.goal)
	run_camera.look_at_door(door + Vector3.UP * 1.3, 0.4, 3.1)

func villagers() -> Array[VillagerController]:
	return _villagers

func hide_spots() -> Array[HideSpot]:
	return _hide_spots

func has_flown() -> bool:
	return _save != null and bool(_save.get_value(TutorialCoach.FLOWN_KEY, false))

func _has_bat() -> bool:
	return _bats.any(func(b: LostBat) -> bool: return b.is_collected)

func lost_bats() -> Array[LostBat]:
	return _bats

func sun_turns() -> int:
	return _sun_turns

func hidden_spot() -> HideSpot:
	return _hidden_spot

## The nearest free hiding spot whose entry is within hide_button_range, or null.
func near_hide_spot() -> HideSpot:
	var best: HideSpot = null
	var best_d := hide_button_range * hide_button_range
	var here := dracula.global_position
	for spot in _hide_spots:
		if spot.is_occupied():
			continue
		var e := spot.entry_position()
		var d := Vector2(e.x - here.x, e.z - here.z).length_squared()
		if d <= best_d:
			best = spot
			best_d = d
	return best

## The context button: hide in the nearest spot, or step out of the one he is in.
func press_hide_button() -> void:
	if not _running or _finished:
		return
	if _hidden_spot:
		if _can_leave_hiding():
			_leave_hide()
		else:
			dracula.play_no_cue()
		return
	go_hide(near_hide_spot())

## The hiding spot whose HideZone (physics layer 5) is under a viewport position.
func pick_hide_spot(viewport_pos: Vector2) -> HideSpot:
	if _hide_spots.is_empty():
		return null
	var cam := get_viewport().get_camera_3d()
	_pick_query.from = cam.project_ray_origin(viewport_pos)
	_pick_query.to = _pick_query.from + cam.project_ray_normal(viewport_pos) * 200.0
	var hit := level.get_world_3d().direct_space_state.intersect_ray(_pick_query)
	if hit.is_empty():
		return null
	var node := hit.collider as Node
	while node and not node is HideSpot:
		node = node.get_parent()
	return node as HideSpot

## Walk to `spot` through shade and hide there (or hide at once if he is already there).
func go_hide(spot: HideSpot) -> void:
	if not _running or _finished or _sun_dragging or spot == null or (dracula.is_hidden() and _hidden_spot == null):
		return
	var grid := level.grid
	var entry := spot.entry_position()
	if spot == _hidden_spot:
		# Tap your own spot: step out into view for rehide_delay, then hide again (fresh timer).
		if spot.max_hide_time <= 0.0 or not _can_leave_hiding():
			move_marker.play_at(entry, spot.max_hide_time <= 0.0)
			return
		move_marker.play_at(entry, true)
		_leave_hide()
		await get_tree().create_timer(rehide_delay, false).timeout
		if is_inside_tree() and _running and _hidden_spot == null and not dracula.is_moving() 				and Vector2(dracula.global_position.x - entry.x, dracula.global_position.z - entry.z).length() <= level.grid.cell_size * 1.2:
			_enter_hide(spot)
		return
	if not _shade_ready():
		_pending_hide = spot   # answered once the shade is exact
		_pending_move = null
		return
	if _hidden_spot and not _can_leave_hiding():
		move_marker.play_at(entry, false)
		dracula.play_no_cue()
		return
	var entry_cell := grid.cell_at(entry)
	var here := dracula.global_position
	if Vector2(here.x - entry.x, here.z - entry.z).length() <= grid.cell_size and not dracula.is_moving():
		_leave_hide()
		_enter_hide(spot)
		return
	var from := grid.nearest_walkable(grid.cell_at(here), 1)
	if not grid.in_bounds(from) or not grid.is_walkable(entry_cell) or grid.find_path(from, entry_cell, true).is_empty():
		move_marker.play_at(entry, false)
		dracula.play_no_cue()
		return
	_leave_hide()
	_walk_cells(from, entry_cell, true, false)
	_hide_target = spot
	move_marker.play_at(entry, true)

func _on_dracula_arrived() -> void:
	var spot := _hide_target
	_hide_target = null
	if spot == null or not _running:
		return
	var entry := spot.entry_position()
	var here := dracula.global_position
	if Vector2(here.x - entry.x, here.z - entry.z).length() <= level.grid.cell_size * 1.2:
		_enter_hide(spot)

func _enter_hide(spot: HideSpot) -> void:
	_hidden_spot = spot
	_hide_target = null
	dracula.hide_in(spot.global_position, _jolt.bind(spot))
	sensor.shielded = spot.shields_sun
	spot.set_occupied(true)
	if _feedback:
		_feedback.hid(spot, true)
	for v in _villagers:
		v.set_target_hidden(true)
	if _bus:
		_bus.dracula_hidden_changed.emit(true)

func _leave_hide() -> void:
	if _hidden_spot == null:
		return
	_hidden_spot.set_occupied(false)
	_jolt(_hidden_spot)
	if _feedback:
		_feedback.hid(_hidden_spot, false)
	_hidden_spot = null
	dracula.leave_hiding()
	sensor.shielded = false
	for v in _villagers:
		v.set_target_hidden(false)
	if _bus:
		_bus.dracula_hidden_changed.emit(false)

## He dives into the hiding place or bursts out of it: it jolts and puffs.
func _jolt(spot: HideSpot) -> void:
	spot.jolt()
	if _fx:
		_fx.dust_at(spot.global_position.lerp(spot.entry_position(), 0.5) + Vector3.UP * 0.6, 1.2, 0.0)

## Max hide time ran out: he is pushed back out at the Entry.
func _on_hide_expired(spot: HideSpot) -> void:
	if spot == _hidden_spot and _running:
		_leave_hide()
		dracula.play_flinch()

## His hiding cell (or a neighbour) is still shaded, so stepping out is safe.
func _can_leave_hiding() -> bool:
	var grid := level.grid
	return grid.in_bounds(grid.nearest_walkable(grid.cell_at(dracula.global_position), 1))

# ── Bite ──────────────────────────────────────────────────────────────────

## Fills the fangs while he stays where he can bite and drains them when he slips out of reach for
## a moment; a guard who notices him, or another guard, starts over. Full = he bites.
func _update_bite(delta: float) -> void:
	var best: VillagerController = null
	var best_d := INF
	for v in _villagers:
		var d := v.global_position.distance_squared_to(dracula.global_position)
		if d < best_d and v.can_be_bitten():
			best = v
			best_d = d
	if best and best != _bite_target:
		if _bite_target:
			_bite_target.show_bite(false)
		_bite_target = best
		_bite_fill = 0.0
	if _bite_target == null:
		return
	_bite_fill += delta / bite_fill_time * (1.0 if best else -2.0)
	if best and best_d < bite_touch * bite_touch:
		_bite_fill = 1.0
	if _bite_fill <= 0.0 or _bite_target.is_alerted():
		_bite_target.show_bite(false)
		_bite_target = null
		_bite_fill = 0.0
		return
	_bite_target.show_bite(true, _bite_fill)
	if best and _bite_fill >= 1.0:
		bite()

## Bite the villager in reach: he stands in a trance. False when there is none.
func bite() -> bool:
	if _bite_target == null or not _running or not _bite_target.can_be_bitten():
		return false
	dracula.play_bite(_bite_target.global_position)
	if _fx:
		_fx.bats_round(_bite_target.global_position + Vector3.UP * 1.5)
	if level.level_number >= flight_from_level and not dracula.flight.is_ready:
		dracula.flight.is_ready = true
		_fly_wait = 1.0   # the bat is on its way into the button
		hud.fly_bat(run_camera.unproject_position(_bite_target.global_position + Vector3.UP * 1.7))
	_bite_target.charm()
	_bite_target = null
	_bite_fill = 0.0
	if _audio:
		_audio.play_sfx(bite_sfx)
	if _haptics:
		_haptics.medium()
	run_camera.shake(0.12, 0.2)
	Engine.time_scale = 0.05
	get_tree().create_timer(bite_freeze, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
	return true

## A villager's attack landed: the run fails with reason "caught" (→ GameBus.game_over).
func _on_caught(_villager: VillagerController) -> void:
	if state != LevelState.PLAYING or not _running:
		return
	set_state(LevelState.DEAD)
	_running = false
	_cancel_move_drag()
	sensor.set_active(false)
	hud.set_controls_enabled(false)
	run_camera.focus_death(caught_focus_time)
	dracula.play_caught_death()

# ── Region preview / goal ─────────────────────────────────────────────────

func _refresh_region() -> void:
	if level == null or level.grid.cols == 0:
		return
	if not _shade_ready():
		return   # sun still moving: wait for the final pass
	if show_goal_connection:
		var grid := level.grid
		var region := region_mask()
		var g := grid.nearest_walkable(grid.cell_at(level.goal.global_position), 2)
		level.goal.set_connected(not region.is_empty() and grid.in_bounds(g) and region[grid.index_of(g)] != 0)
	debug_overlay.mark_dirty()
	if _feedback:
		_feedback.shade_exact()
	_try_pending()

## Every cell he can reach from here (1), for the goal glow and the F3 overlay. Floods the whole map
## (10-46 ms on a PC): never call it on every stop, that froze phones each time he or the sun stopped.
func region_mask() -> PackedByteArray:
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	return grid.region_from(from) if grid.in_bounds(from) else PackedByteArray()

func _on_goal_reached() -> void:
	if state != LevelState.PLAYING or _finished or not _running:
		return
	set_state(LevelState.WON)   # also switches the villagers off (they idle)
	_finished = true
	_running = false
	# Nothing may move or hurt him behind the win panel: no input, no pending moves,
	# no exposure, no detection. Retry / Next reload the scene, so everything starts clean.
	_cancel_move_drag()
	_pending_move = null
	_pending_hide = null
	_hide_target = null
	_path_points = PackedVector3Array()
	_raw_path_points = PackedVector3Array()
	sensor.set_active(false)
	sensor.exposure = 0.0
	sensor.exposure_fraction = 0.0
	_bus.sun_exposure_changed.emit(0.0)
	var walk_in := dracula.enter_door(level.goal)
	run_camera.look_at_door(level.goal.door_position() + Vector3.UP * 1.3, 0.9)
	hud.set_controls_enabled(false)
	if _fx:
		_fx.sparkle_at(level.goal.global_position)
	var bat_found := _has_bat()
	var goals := LevelProgress.goals_of_run(_goals, _run_so_far())
	if _save and bat_found and _entry_id != "":
		LevelProgress.record_bat(_save, _entry_id)
	if _entry_id != "":
		LevelProgress.record_drops(_save, _entry_id, _count_drops())
	if _save:
		_save.set_value(_guide_key(), true)
		if catalog and _entry_id != "":
			LevelProgress.complete(_save, catalog, _entry_id, goals, 100)
		else:   # the old stage_N format would never be read again: don't write it
			push_error("ShadowRun: level not in the catalog, progress not saved: %s" % level.scene_file_path)
		_save.save_game()
	_game.game_over("level_complete")   # → GameBus.game_over("level_complete")
	if _logger:
		_logger.info("ShadowRun: level complete", {"level": level.level_number})
	var next_scene := ""
	if catalog:
		next_scene = catalog.get_next_scene(level.scene_file_path)
	elif level.next_level != "":
		next_scene = level.next_level
	var has_next: bool = next_scene != ""

	await walk_in.finished
	if not is_inside_tree() or _leaving:
		return
	# The door falls shut behind him.
	if _fx:
		_fx.dust_at(level.goal.door_position() + Vector3.BACK * 0.3, 1.6, 0.0)
	run_camera.shake(crypt_shake.x, crypt_shake.y)
	if _haptics:
		_haptics.heavy()
	if _audio:
		_audio.play_sfx(crypt_sfx)
	if _feedback:
		_feedback.win()
	await get_tree().create_timer(win_panel_delay).timeout
	if not is_inside_tree() or _leaving:
		return
	_ui.push_packed(level_complete_panel)
	var panel := _ui.current() as LevelCompletePanel
	if panel:
		panel.show_result(level.level_title, level.level_number, has_next)
		if _feedback:
			panel.moon_shown.connect(_feedback.moon)
		panel.show_goals(_goals, goals | LevelProgress.reached_goals(_save, _entry_id), level.par_sun_turns)
		panel.show_drops(_count_drops(), _drops.size())
		panel.show_cape(Wardrobe.news(_save))
		if has_next or level.is_sunrise():   # beside the road: back to the map, the story's end belongs to the last level on it
			panel.next_requested.connect(_leave.bind(next_scene if has_next else HOME_SCENE))
		else:
			panel.next_requested.connect(_show_ending)
		panel.retry_requested.connect(_leave.bind(level.scene_file_path))
		panel.home_requested.connect(_leave.bind(HOME_SCENE))

# ── Story cards ───────────────────────────────────────────────────────────

## Act opening: once per save, the world paused behind the card until Continue.
func _show_act_card() -> void:
	if level.act_title == "" or story_card == null or _ui == null:
		return
	var key := "seen_act_" + level.act_title
	if _save and bool(_save.get_value(key, false)):
		return
	if _scene and _scene.is_loading():   # never open (and pause) behind the loading curtain
		await _scene.transition_finished
		if not is_inside_tree() or _leaving:
			return
	_ui.push_packed(story_card)
	var card := _ui.current() as StoryCard
	if card == null:
		return
	card.show_card(level.act_art, level.act_kicker, level.act_title, level.act_text, tr("Begin"))
	get_tree().paused = true
	card.tree_exited.connect(func() -> void:   # also on Back
		if is_inside_tree():   # false while the app quits
			get_tree().paused = false)
	card.continue_requested.connect(func() -> void:
		if _save:   # seen once the player has read it, so a card cut short shows again
			_save.set_value(key, true)
			_save.save_game()
		_ui.pop())

## After the last level: the night ending, then the map.
func _show_ending() -> void:
	if story_card == null:
		_leave(HOME_SCENE)
		return
	_ui.pop()
	_ui.push_packed(story_card)
	var card := _ui.current() as StoryCard
	if card == null:
		_leave(HOME_SCENE)
		return
	card.show_card(ending_art, tr("THE END (FOR NOW)"), ending_title, ending_text, tr("Back to the map"))
	card.continue_requested.connect(_leave.bind(HOME_SCENE))

func is_story_card_open() -> bool:
	return _ui != null and _ui.current() is StoryCard

## Presses Continue on the open story card (tests). Returns false if none is open.
func close_story_card() -> bool:
	if not is_story_card_open():
		return false
	(_ui.current() as StoryCard).continue_requested.emit()
	return true

# ── Failure ───────────────────────────────────────────────────────────────

func _on_exposure_changed(value: float) -> void:
	_worst_burn = maxf(_worst_burn, value)
	_bus.sun_exposure_changed.emit(value)

func _on_burned_out() -> void:
	if state != LevelState.PLAYING or not _running:
		return
	set_state(LevelState.DEAD)
	_running = false
	_cancel_move_drag()
	sensor.set_active(false)
	hud.set_controls_enabled(false)
	run_camera.focus_death(1.5)
	dracula.play_burn_death()

## For the goals.
func _run_so_far() -> Dictionary:
	return {"turns": _sun_turns, "par": level.par_sun_turns, "bat": _has_bat(), "seen": _was_seen, "ring": _worst_burn, "drops": _count_drops()}

## Reload this level at the checkpoint taken when the last sun turn began.
func retry_from_checkpoint() -> void:
	_checkpoint.seen = _was_seen
	_checkpoint.burn = _worst_burn
	_use_checkpoint = true
	_leave(level.scene_file_path)

func has_checkpoint() -> bool:
	return _checkpoint.get("scene", "") == level.scene_file_path

## Debug/test hook: ends the level as if Dracula burned.
func force_death() -> void:
	_on_burned_out()

func is_running() -> bool:
	return _running

## Dracula's death animation finished (it already emitted GameBus.player_died).
func _on_death_finished(cause: String) -> void:
	if _finished:
		return
	_finished = true
	set_physics_process(false)
	_game.game_over(cause)   # → GameBus.game_over(cause)
	_ui.push_packed(game_over_panel)
	var panel := _ui.current() as GameOverPanel
	if panel:
		panel.show_results(level.level_title, level.level_number, cause)
		panel.show_checkpoint(_checkpoint.get("scene", "") == level.scene_file_path)
		panel.checkpoint_requested.connect(retry_from_checkpoint)
		panel.retry_requested.connect(_leave.bind(level.scene_file_path))
		panel.home_requested.connect(_leave.bind(HOME_SCENE))
		if LevelProgress.record_try(_save, _entry_id) >= help_after_tries:
			if _help_for != level.scene_file_path and _level_help():
				panel.show_help(tr("Show me the way"))
				panel.help_requested.connect(show_the_way)
			elif catalog and LevelProgress.can_skip(_save, catalog, _entry_id):
				panel.show_help(tr("Skip this level"))
				panel.help_requested.connect(func() -> void:
					LevelProgress.skip(_save, catalog, _entry_id)
					_leave(HOME_SCENE))

func _level_help() -> LevelHelp:
	var path := LevelHelp.path_for(level.scene_file_path)
	return load(path) as LevelHelp if ResourceLoader.exists(path) else null

## Starts the level again, with an arrow to every place and the glove for every turn of the sun.
func show_the_way() -> void:
	_help_for = level.scene_file_path
	_leave(level.scene_file_path)

# ── Pause ─────────────────────────────────────────────────────────────────

func request_pause() -> void:
	if state != LevelState.PLAYING or not _running or _finished or _leaving or not _game.is_playing():
		return
	if is_story_card_open():   # the card holds the pause; Resume would unpause the level under it
		return
	_cancel_move_drag()   # the release would arrive while paused and be lost
	set_state(LevelState.PAUSED)
	_game.pause()   # tree paused → all gameplay nodes stop processing
	_ui.push_packed(pause_panel)
	var panel := _ui.current() as PausePanel
	if panel:
		panel.goals.show_goals(_goals, LevelProgress.goals_of_run(_goals, _run_so_far()), level.par_sun_turns)
		panel.retry_requested.connect(_leave.bind(level.scene_file_path))
		panel.home_requested.connect(_leave.bind(HOME_SCENE))
		panel.settings_requested.connect(_open_settings)

func _open_settings() -> void:
	_ui.push_packed(SETTINGS_PANEL)
	var panel := _ui.current() as SettingsPanel
	panel.setup(_save, _haptics)
	panel.changed.connect(_apply_control_settings)

func _notification(what: int) -> void:
	# Auto-pause when the app goes to the background. Focus loss only counts on
	# mobile (notification shade, incoming call) so desktop testing isn't interrupted.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		request_pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and PlatformUtils.is_mobile():
		request_pause()

# ── Leaving (Next / Retry / Home) ─────────────────────────────────────────

func _leave(scene_path: String) -> void:
	if _leaving:
		return
	_leaving = true
	_skip_intro_for = scene_path if scene_path == level.scene_file_path else ""   # Retry / Restart: no intro pan
	if scene_path != level.scene_file_path or state == LevelState.WON:
		_help_for = ""
	set_state(LevelState.LOADING)
	if _game.state == GameManager.State.PAUSED:
		_game.resume()   # must unpause before changing scenes
	_game.reset()
	while _ui.stack_size() > 0:
		_ui.pop()
	_scene.go_to(scene_path)

func _exit_tree() -> void:
	# GameBus outlives this scene: drop our connections so Retry never leaks them.
	if _bus and _bus.game_started.is_connected(_on_game_started):
		_bus.game_started.disconnect(_on_game_started)
	if sun_rig:
		sun_rig.guard = Callable()
	if _game and _game.is_inside_tree() and _game.state == GameManager.State.PAUSED:
		_game.resume()
	dispose()

# ── Editor-only F6 fallback ───────────────────────────────────────────────

## Boots the composition root when a level is run on its own (F6).
## This is the ONLY place in gameplay code that touches ServiceRegistry,
## and it never runs in exported builds or when launched through Boot → Home → Play.
func _editor_fallback_boot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame   # SceneManager injects one frame after a scene change
	var scene_root := get_tree().current_scene
	if _initialized or not is_inside_tree() or scene_root == null or not scene_root.is_ancestor_of(self):
		return
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if registry == null:
		return
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)   # registers every service in _ready()
	var logger := registry.get_service(&"logger") as Node
	if logger:
		logger.warn("ShadowRunFeature: editor F6 fallback — booted GameService without Boot.tscn")
	for node in scene_root.find_children("*", "", true, false):
		if node.has_method("inject_services"):
			node.inject_services(registry)
	if scene_root.has_method("inject_services"):
		scene_root.inject_services(registry)
