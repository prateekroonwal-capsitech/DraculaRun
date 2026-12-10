class_name ShadowRunFeature
extends GameFeature

## ShadowRunFeature — one puzzle level's lifecycle. Core loop:
##   adjust the sun → shadows (and the ShadeGrid's walkable cells) change →
##   tap a shaded spot (or press and drag to lead him) → Dracula walks the A* path
##   → repeat until the goal.
##
##   SceneManager loads levels/LevelNN.tscn → inject_services() → initialize(deps)
##   → _setup(): configure sun from the level, place Dracula on Start, build the
##     ShadeGrid, arm the sun's exposure guard → GameManager.start()
##   → goal reached: SaveManager.complete_level() → Level Complete panel (Next/Retry/Home)
##   → burned (exposure 100): ash-and-bats death → Game Over panel (Retry/Home)
##   → caught (a villager's attack lands): bats death → Game Over ("caught")
##
## Stealth: VillagerController and HideSpot nodes anywhere under the level are found at
## setup and wired here. Tapping a hiding spot (or ending a drag on it) walks Dracula to
## its Entry through shade and hides him there: invisible to villagers, safe from the sun
## (sensor shielded, sun guard off). Tapping elsewhere makes him leave, if his spot's cell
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
const SUN_MODE_KEY := "sun_control_mode"

@export_group("Startup & Safety")
## Debug logs for level startup steps. Off by default.
@export var debug_startup_logs: bool = false
## Grace period (seconds) at level start where exposure damage is suppressed.
@export var start_exposure_grace_period: float = 1.0

var _exposure_grace_timer: float = 0.0

func _log(msg: String) -> void:
	if debug_startup_logs or OS.is_debug_build():
		print("[SHADOW_RUN %dms] %s" % [Time.get_ticks_msec(), msg])

func set_state(new_state: LevelState) -> void:
	if state == new_state:
		return
	var old_state := state
	state = new_state
	_log("State transition: %s -> %s" % [_state_name(old_state), _state_name(new_state)])
	state_changed.emit(new_state)

	for v in _villagers:
		v.set_active(state == LevelState.PLAYING or state == LevelState.PAUSED)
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
## One yellow ring for both tap and drag moves (fx/MoveMarker.tscn).
@export var move_marker: MoveMarker
@export var level_complete_panel: PackedScene
@export var game_over_panel: PackedScene
## Act opening cards (ShadowLevel.act_title) and the night ending after the last level.
@export var story_card: PackedScene = preload("res://game/scenes/ui/mfw/StoryCard.tscn")
@export var ending_art: Texture2D = preload("res://game/assets/sprites/single/ui/story/ending_night.svg")
@export var ending_title: String = "The Night Comes Back"
@export_multiline var ending_text: String = "The bells fall silent. The Order's machine creaks to a stop, and the sun, at last, goes down.
Count Shadow steps out of his crypt and takes a long, unhurried walk. He has earned it."
@export var pause_panel: PackedScene

@export_group("Touch")
## A press in the play view becomes a DRAG once it moves more than this (viewport px,
## canvas is 1080 wide) or is held longer than drag_start_time; otherwise it is a TAP.
@export var drag_start_distance: float = 25.0
## Move with a floating joystick (shown only while dragging): the push sets a target ahead of
## Dracula; the shade rules are the same as for a drag. Off = the old drag-to-point and tap-to-move.
@export var use_move_stick: bool = true
## How far ahead of Dracula the stick aims (m) at a light and a full push.
@export var stick_reach: Vector2 = Vector2(1.0, 2.6)
## The push sets his speed: below this he walks (faster the further you push), above it he
## speeds up to a full run at a full push (DraculaController.speed_for_push).
@export_range(0.0, 1.0) var stick_run_push: float = 0.55
@export var drag_start_time: float = 0.15
## Finger smoothing while dragging (1/s): filters touch-screen noise; higher = snappier.
@export var finger_smoothing: float = 30.0
## Path updates per second while dragging (only when the target cell changes).
@export var drag_repath_rate: float = 12.0
## The finger must stay over shade across a small sunlit gap this long before he hops.
@export var drag_hop_hold_time: float = 0.2
## Where he waits / stops: each lit neighbour of a cell costs this many cells of distance,
## so he stands a step inside the shadow rather than on its sunny edge (0 = off).
@export var edge_penalty: float = 2.0
## Screen margin fraction (~12%) for edge scrolling.
@export var edge_scroll_margin_ratio: float = 0.12
## Lead distance ahead of Dracula while dragging in edge zones (meters).
@export var edge_lead_distance: float = 2.5
## Hold time inside an edge zone before lead target begins activating (seconds).
@export var edge_lead_hold_time: float = 0.3
## Duration to blend lead target in and out (seconds).
@export var edge_lead_blend_time: float = 0.2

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
## A sun drag (finger, mouse or one Q/E/R/F hold) counts as a sun turn when the sun's
## target moved more than this on either axis; smaller nudges are free.
@export var turn_min_degrees: float = 4.0
## Tapping the spot he hides in makes him step out for this long (seen by villagers, in
## the sun's reach) and hide again with a fresh max_hide_time.
@export var rehide_delay: float = 0.6
## Camera distance behind Dracula per mode, so he sits in the lower-middle of the
## visible play view (joystick: view runs to the bottom; slider: view ends above the strip).
@export var camera_distance_joystick: float = 4.0
@export var camera_distance_slider: float = 5.5

@export_group("Stealth")
## Camera focus time on Dracula when a villager catches him (s).
@export var caught_focus_time: float = 1.5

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
var _pending_tap: Variant = null
var _clock: float = 0.0
var _last_block_time: float = -10.0
var _sun_mode: SunInput.Mode = SunInput.Mode.JOYSTICK
# Move finger: the one touch (-1 = mouse) that started in the play view.
const NO_FINGER := -99
var _finger: int = NO_FINGER
var _finger_start: Vector2 = Vector2.ZERO
var _finger_pos: Vector2 = Vector2.ZERO
var _finger_ground_pos: Vector3 = Vector3.ZERO
var _finger_smooth: Vector2 = Vector2.ZERO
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

## Current stick push (screen axes, length 0..1), or zero when the stick is off or hidden.
func stick_push() -> Vector2:
	return _stick_node.stick() if use_move_stick and _stick_node else Vector2.ZERO
var _drag_dest: Vector2i = Vector2i(-1, -1)
var _drag_world_pos: Variant = null
var _has_drag_world_pos: bool = false
var _repath_wait: float = 0.0
var _hop_label: int = -1          # walk region the finger is held over across a gap
var _hop_since: float = 0.0
var _edge_zone_timer: float = 0.0
var _edge_lead_blend: float = 0.0
var _ray_query: PhysicsRayQueryParameters3D
var _region: PackedByteArray = PackedByteArray()
var _region_from := Vector2i(-1, -1)   # cell _region was flooded from
var _region_version := -1               # ShadeGrid.shade_version it was flooded with
var _path_points: PackedVector3Array = PackedVector3Array()
var _raw_path_points: PackedVector3Array = PackedVector3Array()
var _touches: Dictionary = {}
var _last_pinch_dist: float = -1.0
var _queued_touch_events: Array[Dictionary] = []
var _villagers: Array[VillagerController] = []
var _hide_spots: Array[HideSpot] = []
var _hidden_spot: HideSpot          # where Dracula is hidden (null = not hidden)
## Set by _leave() when the same level reloads (Retry / Restart); static so it survives the reload.
static var _skip_intro_for: String = ""
## Checkpoint taken when a sun turn begins ({scene, pos, yaw, az, el, clock, turns, villagers}); static so
## "Back to last sun turn" on Game Over can reload the level and restore it.
static var _checkpoint: Dictionary = {}
static var _use_checkpoint: bool = false
var _bats: Array[LostBat] = []      # the level's lost bat(s); found ones are saved on completion
var _holds_left: int = 0           # Hold the Sun charges left (auto-sun levels)
var _hold_left: float = 0.0         # seconds the current hold still freezes the schedule
var _sun_turns: int = 0            # sun turns this attempt (scored against level.par_sun_turns)
var _turn_from: Vector2             # sun target (az, el) when the current sun drag began
var _hide_target: HideSpot          # spot he is walking to
var _pending_hide: HideSpot         # hide tap made while the shade was updating
var _pick_query: PhysicsRayQueryParameters3D
var _auto_sun_clock: float = 0.0
var _entry_id: String = ""         # this level's catalog id (progress is saved by id)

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
	print("[STARTUP %dms] ShadowRunFeature.inject_services: registry=%s" % [Time.get_ticks_msec(), registry != null])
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
	print("[STARTUP %dms] ShadowRunFeature.initialize: initialized=%s level=%s" % [Time.get_ticks_msec(), _initialized, level != null])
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
	if level == null:
		level = _find_ancestor_level()
		print("[STARTUP %dms] ShadowRunFeature: _find_ancestor_level returned %s" % [Time.get_ticks_msec(), level != null])
	print("[STARTUP %dms] Dependencies: game=%s scene=%s ui=%s bus=%s level=%s" % [
		Time.get_ticks_msec(), _game != null, _scene != null, _ui != null, _bus != null, level != null
	])
	if _game == null or _scene == null or _ui == null or _bus == null or level == null:
		push_error("ShadowRunFeature: missing required dependency (game/scene/ui/bus/level)")
		return
	_setup.call_deferred()

func _ready() -> void:
	print("[STARTUP %dms] ShadowRunFeature._ready" % Time.get_ticks_msec())
	process_physics_priority = 20   # after Dracula (0) and ShadowSensor (10)
	set_process(false)
	set_physics_process(false)      # PDF §4: idle until the level starts
	_ray_query = PhysicsRayQueryParameters3D.new()
	_pick_query = PhysicsRayQueryParameters3D.new()
	_pick_query.collide_with_areas = true
	_pick_query.collide_with_bodies = false
	_pick_query.collision_mask = HideSpot.HIDE_LAYER_BIT
	if not _initialized:
		var reg: Node = get_node_or_null("/root/ServiceRegistry")
		if reg:
			print("[STARTUP %dms] ShadowRunFeature._ready: auto-wiring from ServiceRegistry" % Time.get_ticks_msec())
			inject_services(reg)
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
	_apply_sun_mode(_load_sun_mode())

	# 3. Configure camera overrides and follow
	run_camera.hud = hud
	run_camera.center_x = level.center_x()
	if level:
		run_camera.level_bounds = level.get_level_bounds()
	run_camera.apply_level_overrides(level.camera_pitch, level.camera_distance, level.camera_height)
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
		_log("restored checkpoint: %s" % str(cp))

	# 7. Wire signals
	sensor.setup(dracula.get_sample_points(), sun_rig)
	sensor.exposure_changed.connect(_on_exposure_changed)
	sensor.burned_out.connect(_on_burned_out)
	sensor.reset()
	sun_rig.guard = _sun_is_safe if sun_guard_enabled and not level.auto_sun else Callable()
	sun_rig.sun_moved.connect(_on_sun_moved)
	sun_rig.settled.connect(_on_sun_settled)
	sun_rig.guard_blocked.connect(_on_guard_blocked)
	grid.shade_updated.connect(_refresh_region)
	level.goal.reached.connect(_on_goal_reached)
	dracula.arrived.connect(_refresh_region)
	dracula.arrived.connect(_on_dracula_arrived)
	_setup_stealth()
	if not cp.is_empty():
		var times: Array = cp.get("villagers", [])
		for i in mini(times.size(), _villagers.size()):
			_villagers[i].skip_to(times[i])
	dracula.death_finished.connect(_on_death_finished)
	hud.bind_sun(sun_rig)
	hud.set_level_title(level.level_title, level.level_number)
	hud.set_sun_locked(level.auto_sun)
	hud.show_sun_turns(not level.auto_sun)
	hud.set_sun_turns(_sun_turns, level.par_sun_turns)
	if level.auto_sun:
		hud.set_sun_countdown(level.auto_sun_hold_time + level.auto_sun_first_hold_bonus, false)
	hud.pause_requested.connect(request_pause)
	hud.debug_toggle_requested.connect(debug_overlay.toggle)
	hud.sun_drag_started.connect(_on_sun_drag_started)
	hud.sun_drag_ended.connect(_on_sun_drag_ended)
	hud.sun_hold_requested.connect(request_sun_hold)
	_holds_left = level.hold_charges if level.auto_sun else 0
	hud.set_sun_holds(_holds_left)
	debug_overlay.setup(grid, sensor, sun_rig, dracula, self)
	_bus.game_started.connect(_on_game_started)
	if _bus.has_signal("game_resumed") and not _bus.game_resumed.is_connected(_on_game_resumed):
		_bus.game_resumed.connect(_on_game_resumed)
	if _game.state != GameManager.State.IDLE:
		_game.reset()
	_refresh_region()
	hud.show_title("LEVEL %d" % level.level_number, title_time)
	# Hint / tutorial play once per level (saved), never again on Retry or a replay.
	var seen_key := "seen_intro_" + (_entry_id if _entry_id != "" else str(level.level_number))
	var seen := _save != null and bool(_save.get_value(seen_key, false))
	var coach := TutorialCoach.new()
	add_child(coach)
	coach.setup(self, level.hands_on_tutorial and not seen)
	if not seen and level.hands_on_tutorial:
		pass   # the coach teaches by doing instead of text
	elif not seen and not level.tutorial_steps.is_empty():
		hud.show_tutorial(level.tutorial_steps, level.tutorial_step_time)
	elif not seen and level.hint != "":
		hud.show_hint(level.hint, 5.0)
	if _save and not seen:
		_save.set_value(seen_key, true)
		_save.save_game()
	_show_act_card()

	# 8. Warm-up GPU shaders and particles behind loading curtain
	_log("warming up particles...")
	if dracula.smoke:
		dracula.smoke.emitting = true
		dracula.smoke.emitting = false
	if dracula.embers:
		dracula.embers.emitting = true
		dracula.embers.emitting = false
	if dracula.bats:
		dracula.bats.emitting = true
		dracula.bats.emitting = false
	await get_tree().process_frame
	await get_tree().process_frame

	# 9. Signal readiness so SceneManager fades out curtain
	_log("level_ready emitting!")
	_is_level_ready = true
	level_ready.emit()
	start()

func start() -> void:
	_log("start() called -> entering INTRO")
	super.start()
	_game.start()

	# 10. Start Intro Sequence
	set_state(LevelState.INTRO)
	if level.goal and run_camera:
		var on_intro_done := func() -> void:
			_log("intro finished -> entering PLAYING")
			set_state(LevelState.PLAYING)
		run_camera.intro_finished.connect(on_intro_done, CONNECT_ONE_SHOT)
		run_camera.play_intro(level.goal.global_position, dracula.global_position, _save, _entry_id if _entry_id != "" else str(level.level_number))
		if _skip_intro_for == level.scene_file_path:
			_skip_intro_for = ""
			run_camera.skip_intro(true)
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

	dracula.set_burn_state(sensor.exposure, sensor.exposure_fraction)
	if level.auto_sun:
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
	if not _move_dragging or _finger == NO_FINGER:
		return
	_update_drag_target_and_marker(delta)

func _get_edge_drag_direction() -> Vector3:
	if use_move_stick or not hud or not hud.is_in_play_view(_finger_pos):
		return Vector3.ZERO
	var rect: Rect2 = hud.get_play_view_rect() if hud else get_viewport().get_visible_rect()
	var mx: float = rect.size.x * edge_scroll_margin_ratio
	var my: float = rect.size.y * edge_scroll_margin_ratio

	var scroll_dir := Vector3.ZERO
	# Bottom of screen (toward +Z in 3D ground plane)
	if _finger_pos.y > rect.end.y - my:
		scroll_dir.z += 1.0
	# Top of screen (toward -Z in 3D ground plane)
	elif _finger_pos.y < rect.position.y + my:
		scroll_dir.z -= 1.0

	# Right of screen (toward +X in 3D ground plane)
	if _finger_pos.x > rect.end.x - mx:
		scroll_dir.x += 1.0
	# Left of screen (toward -X in 3D ground plane)
	elif _finger_pos.x < rect.position.x + mx:
		scroll_dir.x -= 1.0

	return scroll_dir.normalized() if scroll_dir != Vector3.ZERO else Vector3.ZERO

func _update_drag_target_and_marker(delta: float) -> void:
	if not _move_dragging or move_marker == null or not is_instance_valid(level) or level.grid == null:
		return

	# 1. Edge-zone lead timer and smooth blend (Fix 5: only after holding for edge_lead_hold_time, blend over edge_lead_blend_time)
	var edge_dir := _get_edge_drag_direction()
	if edge_dir != Vector3.ZERO:
		_edge_zone_timer += delta
	else:
		_edge_zone_timer = 0.0

	if _edge_zone_timer >= edge_lead_hold_time:
		_edge_lead_blend = minf(1.0, _edge_lead_blend + delta / maxf(0.01, edge_lead_blend_time))
	else:
		_edge_lead_blend = maxf(0.0, _edge_lead_blend - delta / maxf(0.01, edge_lead_blend_time))

	# 2. Raycast latest finger position to ground using current camera transform (Fix 2: screen refresh rate)
	_finger_smooth = _finger_smooth.lerp(_finger_pos, 1.0 - exp(-finger_smoothing * delta)) if delta > 0.0 else _finger_pos
	var ground: Variant = ground_point(_finger_smooth)
	if ground != null:
		_finger_ground_pos = ground
	elif _finger_ground_pos == Vector3.ZERO and is_instance_valid(dracula):
		_finger_ground_pos = dracula.global_position

	# 3. Calculate target position with smooth edge-lead blend
	var raw_target := _finger_ground_pos
	if use_move_stick and _stick_node:
		# Stick: aim ahead of him along the push (camera has no yaw: screen right = +x, down = +z).
		var push := _stick_node.follow(_finger_pos)
		raw_target = dracula.global_position
		if push != Vector2.ZERO:
			dracula.set_cruise_speed(dracula.speed_for_push(push.length(), stick_run_push))
			raw_target += Vector3(push.x, 0.0, push.y).normalized() * lerpf(stick_reach.x, stick_reach.y, push.length())
	if _edge_lead_blend > 0.0 and is_instance_valid(dracula):
		var lead_world: Vector3 = dracula.global_position + edge_dir * edge_lead_distance
		var bounds := level.get_level_bounds()
		lead_world.x = clampf(lead_world.x, bounds.position.x + 0.2, bounds.end.x - 0.2)
		lead_world.z = clampf(lead_world.z, bounds.position.y + 0.2, bounds.end.y - 0.2)
		raw_target = _finger_ground_pos.lerp(lead_world, _edge_lead_blend)

	# 4. Check shade and smoothly clamp to boundary if over sunlight or unreachable ground (Fix 4: on boundary, not cell center)
	var grid := level.grid
	var target_cell := grid.cell_at(raw_target)
	var from_cell := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	var labels := grid.walk_labels()
	var my_label := labels[grid.index_of(from_cell)] if grid.in_bounds(from_cell) else -1
	var is_in_my_shade := grid.in_bounds(target_cell) and grid.is_walkable(target_cell) and (labels[grid.index_of(target_cell)] == my_label)

	var marker_target := raw_target
	if not is_in_my_shade and my_label >= 0:
		var key := Vector4i(target_cell.x, target_cell.y, my_label, grid.shade_version)
		if key != _nearest_key:
			_nearest_key = key
			_nearest_cell = grid.nearest_with_label(target_cell, labels, my_label, edge_penalty)
		var dest_cell := _nearest_cell
		if grid.in_bounds(dest_cell):
			var c_center := grid.cell_center(dest_cell)
			var half := grid.cell_size * 0.45
			marker_target.x = clampf(raw_target.x, c_center.x - half, c_center.x + half)
			marker_target.z = clampf(raw_target.z, c_center.z - half, c_center.z + half)
			marker_target.y = c_center.y

	_drag_world_pos = marker_target
	_has_drag_world_pos = true

	# 5. Position marker on exact ground point (Fix 3: no cell center snapping!). The stick shows no ring.
	if not use_move_stick:
		move_marker.hold_at(marker_target, _edge_lead_blend > 0.05)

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

## True when moves may be planned on the shade grid. Normally the sun must be at rest and
## the shade exact; on auto-sun levels the player keeps moving while the sun sweeps, using
## the shade as it is being updated (about 10 times a second).
func _shade_ready() -> bool:
	return level.auto_sun or (sun_rig.is_settled() and not level.grid.is_busy())

## Auto-sun levels: steer the sun along the level's schedule (ShadowLevel.auto_sun_state).
func _step_auto_sun(delta: float) -> void:
	if _hold_left > 0.0:   # Hold the Sun: the schedule stands still
		_hold_left -= delta
		hud.set_sun_held(_hold_left)
		return
	_auto_sun_clock += delta
	var st := level.auto_sun_state(_auto_sun_clock)
	var angle: Vector2 = st.angle
	if absf(angle.x - sun_rig.target_azimuth) > 0.001 or absf(angle.y - sun_rig.target_elevation) > 0.001:
		sun_rig.set_target(angle.x, angle.y)
	hud.set_sun_countdown(st.time_left, st.moving)

## Hold the Sun (auto-sun levels): spend a charge to freeze the schedule for hold_seconds.
func request_sun_hold() -> void:
	if state != LevelState.PLAYING or not level.auto_sun or _holds_left <= 0 or _hold_left > 0.0:
		return
	_holds_left -= 1
	_hold_left = level.hold_seconds
	hud.set_sun_holds(_holds_left)
	hud.set_sun_held(_hold_left)

func is_sun_held() -> bool:
	return _hold_left > 0.0

## Schedule time on an auto-sun level (s since PLAYING started) and the current phase.
func auto_sun_state() -> Dictionary:
	return level.auto_sun_state(_auto_sun_clock)

func _on_sun_moved(_az: float, _el: float) -> void:
	if level and level.grid.cols > 0:
		level.grid.request_refresh()

func _on_sun_settled() -> void:
	# Exact walkable area once the sun is at rest (a fast pass over a few frames);
	# taps wait for it via _pending_tap and shade_updated.
	level.grid.refresh_soon()

func _load_sun_mode() -> SunInput.Mode:
	if _save == null:
		return default_sun_mode
	return SunInput.mode_from_key(str(_save.get_value(SUN_MODE_KEY, SunInput.MODE_KEYS[default_sun_mode])), default_sun_mode)

## Shows the chosen control, re-frames the camera for that play view.
func _apply_sun_mode(mode: SunInput.Mode) -> void:
	_sun_mode = mode
	if hud and is_instance_valid(hud):
		hud.set_sun_mode(mode)
	if run_camera and is_instance_valid(run_camera):
		run_camera.distance = camera_distance_joystick if mode == SunInput.Mode.JOYSTICK else camera_distance_slider

## Pause panel switch: apply now (visible on resume) and persist across levels / restarts.
func _on_sun_mode_chosen(mode: SunInput.Mode) -> void:
	if mode == _sun_mode:
		return
	_apply_sun_mode(mode)
	if _save:
		_save.set_value(SUN_MODE_KEY, SunInput.MODE_KEYS[mode])
		_save.save_game()
	if _logger:
		_logger.info("ShadowRun: sun control mode", {"mode": SunInput.MODE_KEYS[mode]})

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
	_turn_from = Vector2(sun_rig.target_azimuth, sun_rig.target_elevation)
	if state == LevelState.PLAYING and not level.auto_sun and _hidden_spot == null 			and sensor.exposure_fraction == 0.0 and not dracula.is_dead_or_dying():
		_checkpoint = {"scene": level.scene_file_path, "pos": dracula.global_position, "yaw": dracula.global_rotation.y,
			"az": _turn_from.x, "el": _turn_from.y, "clock": _clock, "turns": _sun_turns,
			"villagers": _villagers.map(func(v: VillagerController) -> float: return v.timeline_time())}
	if run_camera:
		run_camera.set_planning_active(true)
	dracula.stop_at_next_waypoint()   # he stands still while the sun moves

func _on_sun_drag_ended() -> void:
	_sun_dragging = false
	var moved := (Vector2(sun_rig.target_azimuth, sun_rig.target_elevation) - _turn_from).abs()
	if state == LevelState.PLAYING and not level.auto_sun and maxf(moved.x, moved.y) > turn_min_degrees:
		_sun_turns += 1
		hud.set_sun_turns(_sun_turns, level.par_sun_turns)
	if run_camera:
		run_camera.set_planning_active(false)
	_drag_dest = Vector2i(-1, -1)     # a move-drag still held resumes once shade is exact
	if level and level.grid:
		level.grid.refresh_soon()
	if sun_rig.is_settled():
		_on_sun_settled()

# ── Tap / drag to move ────────────────────────────────────────────────────
# Touches that start on the sun joystick are consumed by SunJoystick in _input() and never
# arrive here, so the sun and Dracula never steal each other's touches. One finger
# leads Dracula; extra fingers in the play view are ignored.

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
			if not hud.is_in_play_view(st.position):
				return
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
		_finger_smooth = pos
		_finger_time = _clock
		_move_dragging = false
		_edge_zone_timer = 0.0
		_edge_lead_blend = 0.0
		var g: Variant = ground_point(pos)
		if g != null:
			_finger_ground_pos = g
		get_viewport().set_input_as_handled()
		return
	if index != _finger:
		return
	_finger = NO_FINGER
	get_viewport().set_input_as_handled()
	if _move_dragging:
		_end_move_drag(pos)
	else:
		handle_tap(pos)

func _on_finger_moved(pos: Vector2) -> void:
	_finger_pos = pos
	if not _move_dragging and pos.distance_to(_finger_start) > drag_start_distance:
		_begin_move_drag()
	get_viewport().set_input_as_handled()

## A tap at a viewport position (public so tests can drive it).
func handle_tap(viewport_pos: Vector2) -> void:
	if _sun_dragging or not hud.is_in_play_view(viewport_pos):
		return
	var spot := pick_hide_spot(viewport_pos)
	if spot:
		go_hide(spot)
		return
	if use_move_stick:
		return   # moving is the stick's job: a tap on the ground does nothing (no ring)
	var world: Variant = ground_point(viewport_pos)
	if world != null:
		move_to(world)

## Ground point under a viewport position, or null when the ray misses the ground plane.
func ground_point(viewport_pos: Vector2) -> Variant:
	var cam := get_viewport().get_camera_3d()
	var origin := cam.project_ray_origin(viewport_pos)
	var normal := cam.project_ray_normal(viewport_pos)
	if absf(normal.y) < 0.0001:
		return null
	var t := (level.grid.global_position.y - origin.y) / normal.y
	if t <= 0.0:
		return null
	return origin + normal * t

## Test hooks: the same press / move / release path a finger takes (synthetic touch index, so a real mouse never interferes).
func begin_drag_at(viewport_pos: Vector2) -> void:
	_on_finger(SunInput.TEST_TOUCH, viewport_pos, true)
	if _finger == SunInput.TEST_TOUCH:
		_begin_move_drag()

func drag_to(viewport_pos: Vector2) -> void:
	if _finger != NO_FINGER:
		_finger_pos = viewport_pos
		_finger_smooth = viewport_pos   # hooks jump straight to the point
		_update_drag_target_and_marker(0.016)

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
	_hop_label = -1
	_edge_zone_timer = 0.0
	_edge_lead_blend = 0.0
	var initial_world: Variant = ground_point(_finger_pos)
	if initial_world != null:
		_finger_ground_pos = initial_world
		_drag_world_pos = initial_world
		_has_drag_world_pos = true
	else:
		_finger_ground_pos = dracula.global_position if is_instance_valid(dracula) else Vector3.ZERO
		_drag_world_pos = _finger_ground_pos
		_has_drag_world_pos = false
	dracula.set_drag_state(true, false)
	_repath_wait = 1.0 / maxf(1.0, drag_repath_rate)
	if use_move_stick and _move_stick():
		_stick_node.show_at(_finger_start)
		_stick_node.follow(_finger_pos)
		_drag_world_pos = dracula.global_position   # no jump toward the finger: the push decides
		_has_drag_world_pos = true
		move_marker.fade_out()
	_update_drag_target_and_marker(0.0)
	_drag_update()

## One drag re-path: lead Dracula toward the cell under the finger, staying in his
## connected shade. Over sun / walls / other shade he heads for the nearest cell of his
## own shade region and waits there; across a small gap he hops only after the finger
## has been held over the far shade for drag_hop_hold_time.
func _drag_update() -> void:
	if _sun_dragging or not _shade_ready():
		return   # he stands still while the sun moves; shade must be exact
	if dracula.is_moving() and dracula.has_pending_hop():
		return   # never re-route mid-hop
	if _drag_world_pos == null:
		return
	if use_move_stick and stick_push() == Vector2.ZERO:
		if dracula.is_moving() and not dracula.has_pending_hop():
			dracula.stop_soon()   # stick centred: ease to a stop
		_drag_dest = Vector2i(-1, -1)
		return
	var world: Variant = _drag_world_pos
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	if not grid.in_bounds(from):
		return
	var labels := grid.walk_labels()
	var mine := labels[grid.index_of(from)]
	var target := grid.cell_at(world)
	var target_label := labels[grid.index_of(target)] if grid.in_bounds(target) else -1
	var dest := grid.nearest_with_label(target, labels, mine, edge_penalty)
	var in_edge := _get_edge_drag_direction() != Vector3.ZERO
	var snapped := target_label != mine

	# Determine if destination is clamped at a shadow edge
	var clamped_at_edge := false
	if in_edge:
		if not grid.in_bounds(target) or not grid.is_walkable(target) or target_label != mine:
			clamped_at_edge = true
	elif snapped:
		clamped_at_edge = true

	dracula.set_drag_state(true, clamped_at_edge)

	var hop := false
	if snapped:
		var edge := grid.nearest_with_label(target, labels, mine)
		var gap := Vector2(edge - target).length() * grid.cell_size
		if target_label >= 0 and grid.in_bounds(edge) and gap <= grid.max_hop_distance + 0.001:
			if _hop_label != target_label:
				_hop_label = target_label
				_hop_since = _clock
			elif _clock - _hop_since >= drag_hop_hold_time:
				hop = true
		else:
			_hop_label = -1
	else:
		_hop_label = -1
	if hop:
		var landing := grid.nearest_with_label(target, labels, target_label, edge_penalty)
		if landing == _drag_dest or _walk_cells(from, landing, true, true):
			_drag_dest = landing
			return
	if not grid.in_bounds(dest):
		return
	if dest == _drag_dest and (snapped or not (in_edge and dracula.get_remaining_distance() < 1.2)):
		return   # same spot: re-walking it would only restart his path
	# Slow drag over sun: the edge cell he waits on flips between neighbours as the finger creeps;
	# ignore one-cell changes so he holds still instead of turning back and forth. Standing still,
	# a one-cell nudge right beside him is ignored too (no tiny turn-and-step).
	if grid.in_bounds(_drag_dest) and absi(dest.x - _drag_dest.x) <= 1 and absi(dest.y - _drag_dest.y) <= 1 			and (snapped or (not dracula.is_moving() and absi(dest.x - from.x) <= 1 and absi(dest.y - from.y) <= 1)):
		return
	_drag_dest = dest
	if dest == from and not dracula.is_moving():
		return
	_walk_cells(from, dest, false, not use_move_stick or stick_push().length() >= stick_run_push)

func _end_move_drag(viewport_pos: Vector2) -> void:
	_move_dragging = false
	_has_drag_world_pos = false
	_edge_zone_timer = 0.0
	_edge_lead_blend = 0.0
	dracula.set_drag_state(false, false)
	if use_move_stick:
		if _stick_node:
			_stick_node.hide_stick()
		_drag_world_pos = null
		if not dracula.has_pending_hop():
			dracula.stop_soon()   # let go: he eases to a stop where he is
		return
	var spot := pick_hide_spot(viewport_pos) if hud and hud.is_in_play_view(viewport_pos) else null
	if spot:
		_drag_world_pos = null
		move_marker.fade_out()
		go_hide(spot)
		return
	var grid := level.grid
	var world: Variant = _drag_world_pos
	if world == null and hud and hud.is_in_play_view(viewport_pos):
		world = ground_point(viewport_pos)
	_drag_world_pos = null
	if world == null:
		_settle_marker_on_drag_dest()
		dracula.play_no_cue()
		return
	if _sun_dragging or not _shade_ready():
		move_marker.fade_out()
		_pending_tap = world   # answered (or refused) once the shade is exact
		return
	var target := grid.cell_at(world)
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	# Release over reachable shade = final destination (a short hop is fine: it was
	# deliberate), nudged off the sunny edge. Anything else: he finishes at the last
	# valid point and shakes his head.
	if grid.is_walkable(target) and grid.in_bounds(from):
		var labels := grid.walk_labels()
		var final := grid.nearest_with_label(target, labels, labels[grid.index_of(target)], edge_penalty)
		if final == _drag_dest or _walk_cells(from, final, true, true):
			_drag_dest = final
			move_marker.play_at(grid.cell_center(final), true)
			return
	# Invalid release: he finishes at the last valid point; the ring settles there.
	_settle_marker_on_drag_dest()
	dracula.play_no_cue()

func _settle_marker_on_drag_dest() -> void:
	if level.grid.in_bounds(_drag_dest):
		move_marker.play_at(level.grid.cell_center(_drag_dest), true)
	else:
		move_marker.fade_out()

func _cancel_move_drag() -> void:
	_finger = NO_FINGER
	_has_drag_world_pos = false
	_drag_world_pos = null
	_queued_touch_events.clear()
	dracula.set_drag_state(false, false)
	if _stick_node:
		_stick_node.hide_stick()
	if _move_dragging:
		_move_dragging = false
		move_marker.fade_out()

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
	if use_move_stick and stick_push() != Vector2.ZERO:
		dracula.set_cruise_speed(dracula.speed_for_push(stick_push().length(), stick_run_push))
	if run_camera:
		run_camera.notify_dracula_moving()
	return true

## Walk to a world point if a shaded route exists; otherwise show the "no" cue.
func move_to(world: Vector3) -> void:
	if not _running or _finished or _sun_dragging:
		return
	if not _shade_ready():
		_pending_tap = world   # shade still updating: answer as soon as it is exact
		_pending_hide = null
		return
	_hide_target = null
	var grid := level.grid
	if _hidden_spot:
		# He only leaves his hiding spot for a spot he can actually walk to.
		if not _can_leave_hiding() or not _can_walk_to(world):
			move_marker.play_at(world, false)
			dracula.play_no_cue()
			return
		_leave_hide()
	var target := grid.cell_at(world)
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	if target == from and not dracula.is_moving():
		move_marker.play_at(grid.cell_center(target), true)
		return
	if not grid.in_bounds(from) or not grid.is_walkable(target) or _known_unreachable(from, target) 			or not _walk_cells(from, target, true, false):
		move_marker.play_at(world, false)
		dracula.play_no_cue()
		return
	move_marker.play_at(grid.cell_center(target), true)

## True when the cached region (same cell, same shade pass) already says `to` can't be reached,
## so the tap is refused without an A* that would search every reachable cell.
func _known_unreachable(from: Vector2i, to: Vector2i) -> bool:
	var grid := level.grid
	return not level.auto_sun and _region_version == grid.shade_version and _region_from == from 		and not _region.is_empty() and grid.in_bounds(to) and _region[grid.index_of(to)] == 0

## True when nothing is pending: no finger down, Dracula still, no queued tap, sun at rest, shade exact.
func is_idle() -> bool:
	return _finger == NO_FINGER and not dracula.is_moving() and _pending_tap == null \
		and sun_rig.is_settled() and not level.grid.is_busy()

func current_path() -> PackedVector3Array:
	return _path_points if dracula.is_moving() else PackedVector3Array()

func raw_path() -> PackedVector3Array:
	return _raw_path_points if dracula.is_moving() else PackedVector3Array()

func _try_pending_tap() -> void:
	if not _shade_ready():
		return
	if _pending_hide:
		var spot := _pending_hide
		_pending_hide = null
		go_hide(spot)
		return
	if _pending_tap == null:
		return
	var w: Vector3 = _pending_tap
	_pending_tap = null
	move_to(w)

# ── Stealth: villagers and hiding spots ───────────────────────────────────

func _setup_stealth() -> void:
	_villagers.clear()
	_hide_spots.clear()
	_bats.clear()
	for node in level.find_children("*", "Node3D", true, false):
		if not (node as Node3D).is_visible_in_tree():
			continue   # hidden in the editor = not part of the level
		if node is VillagerController:
			var v := node as VillagerController
			v.setup(dracula, level.grid, sensor, _bus)
			v.caught.connect(_on_caught)
			_villagers.append(v)
			level.grid.add_moving_caster(v)   # his shadow is shade Dracula can walk in
		elif node is LostBat:
			_bats.append(node as LostBat)
		elif node is HideSpot:
			var spot := node as HideSpot
			spot.expired.connect(_on_hide_expired.bind(spot))
			_hide_spots.append(spot)
	_log("stealth: %d villagers, %d hiding spots" % [_villagers.size(), _hide_spots.size()])

func villagers() -> Array[VillagerController]:
	return _villagers

func hide_spots() -> Array[HideSpot]:
	return _hide_spots

func lost_bats() -> Array[LostBat]:
	return _bats

func sun_turns() -> int:
	return _sun_turns

func hidden_spot() -> HideSpot:
	return _hidden_spot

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
	if not _running or _finished or _sun_dragging or spot == null:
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
		_pending_tap = null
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
	dracula.hide_in(spot.global_position)
	sensor.shielded = spot.shields_sun
	spot.set_occupied(true)
	for v in _villagers:
		v.set_target_hidden(true)
	move_marker.fade_out()
	if _bus:
		_bus.dracula_hidden_changed.emit(true)

func _leave_hide() -> void:
	if _hidden_spot == null:
		return
	_hidden_spot.set_occupied(false)
	_hidden_spot = null
	dracula.leave_hiding()
	sensor.shielded = false
	for v in _villagers:
		v.set_target_hidden(false)
	if _bus:
		_bus.dracula_hidden_changed.emit(false)

## Max hide time ran out: he is pushed back out at the Entry.
func _on_hide_expired(spot: HideSpot) -> void:
	if spot == _hidden_spot and _running:
		_leave_hide()
		dracula.play_flinch()

## His hiding cell (or a neighbour) is still shaded, so stepping out is safe.
func _can_leave_hiding() -> bool:
	var grid := level.grid
	return grid.in_bounds(grid.nearest_walkable(grid.cell_at(dracula.global_position), 1))

func _can_walk_to(world: Vector3) -> bool:
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	var target := grid.cell_at(world)
	if not grid.in_bounds(from) or not grid.is_walkable(target):
		return false
	return from == target or not grid.find_path(from, target, true).is_empty()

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
		return   # sun still moving: the region only feeds the goal glow and the F3 overlay, so wait for the final pass
	var grid := level.grid
	var from := grid.nearest_walkable(grid.cell_at(dracula.global_position), 1)
	_region = grid.region_from(from) if grid.in_bounds(from) else PackedByteArray()
	_region_from = from
	_region_version = grid.shade_version
	# No outline is drawn in gameplay: the reachable region only drives pathfinding,
	# the goal glow and the F3 debug overlay.
	var connected := false
	if not _region.is_empty():
		var g := grid.nearest_walkable(grid.cell_at(level.goal.global_position), 2)
		connected = grid.in_bounds(g) and _region[grid.index_of(g)] != 0
	level.goal.set_connected(connected and show_goal_connection)
	debug_overlay.mark_dirty()
	_try_pending_tap()

func region_mask() -> PackedByteArray:
	return _region

func _on_goal_reached() -> void:
	if state != LevelState.PLAYING or _finished or not _running:
		return
	set_state(LevelState.WON)   # also switches the villagers off (they idle)
	_finished = true
	_running = false
	# Nothing may move or hurt him behind the win panel: no input, no pending moves,
	# no exposure, no detection. Retry / Next reload the scene, so everything starts clean.
	_cancel_move_drag()
	_pending_tap = null
	_pending_hide = null
	_hide_target = null
	_path_points = PackedVector3Array()
	_raw_path_points = PackedVector3Array()
	sensor.set_active(false)
	sensor.exposure = 0.0
	sensor.exposure_fraction = 0.0
	_bus.sun_exposure_changed.emit(0.0)
	dracula.halt(level.goal.global_position)
	dracula.play_victory_hop()
	hud.set_controls_enabled(false)
	var stars := LevelProgress.stars_for(_sun_turns, level.par_sun_turns)
	var bat_found := _bats.any(func(b: LostBat) -> bool: return b.is_collected)
	if _save and bat_found and _entry_id != "":
		LevelProgress.record_bat(_save, _entry_id)
	if _save:
		if catalog and _entry_id != "":
			LevelProgress.complete(_save, catalog, _entry_id, stars, 100)
		else:
			_save.complete_level(level.level_number, stars, 100)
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

	_ui.push_packed(level_complete_panel)
	var panel := _ui.current() as LevelCompletePanel
	if panel:
		panel.show_result(level.level_title, level.level_number, has_next)
		panel.show_score(stars, _sun_turns, 0 if level.auto_sun else level.par_sun_turns)
		panel.show_bat(not _bats.is_empty(), bat_found or LevelProgress.has_bat(_save, _entry_id))
		if has_next:
			panel.next_requested.connect(_leave.bind(next_scene))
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
	if _save:
		_save.set_value(key, true)
		_save.save_game()
	_ui.push_packed(story_card)
	var card := _ui.current() as StoryCard
	if card == null:
		return
	card.show_card(level.act_art, level.act_kicker, level.act_title, level.act_text, "Begin")
	get_tree().paused = true
	card.tree_exited.connect(func() -> void: get_tree().paused = false)   # also on Back
	card.continue_requested.connect(func() -> void: _ui.pop())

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
	card.show_card(ending_art, "THE END (FOR NOW)", ending_title, ending_text, "Back to the map")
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

## Debug/test hook: ends the level as if Dracula burned.
## Reload this level at the checkpoint taken when the last sun turn began.
func retry_from_checkpoint() -> void:
	_use_checkpoint = true
	_leave(level.scene_file_path)

func has_checkpoint() -> bool:
	return _checkpoint.get("scene", "") == level.scene_file_path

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

# ── Pause ─────────────────────────────────────────────────────────────────

func request_pause() -> void:
	if state != LevelState.PLAYING or not _running or _finished or _leaving or not _game.is_playing():
		return
	_cancel_move_drag()   # the release would arrive while paused and be lost
	set_state(LevelState.PAUSED)
	_game.pause()   # tree paused → all gameplay nodes stop processing
	_ui.push_packed(pause_panel)
	var panel := _ui.current() as PausePanel
	if panel:
		panel.retry_requested.connect(_leave.bind(level.scene_file_path))
		panel.home_requested.connect(_leave.bind(HOME_SCENE))
		panel.set_sun_mode(_sun_mode)
		panel.sun_mode_changed.connect(_on_sun_mode_chosen)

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
## This is the ONLY place in gameplay code that touches ServiceRegistry / /root,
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
