class_name SceneManager
extends Node

# SceneManager — async threaded loading with preload cache
# PDF §5 (Big scenes): preload_scene() loads the resource into memory without
#   instantiating it. go_to() reuses the cached resource so the scene tree
#   change happens with zero disk-read stall.
# PDF §6 Time Complexity: _preloaded is a Dictionary → O(1) lookup.

signal transition_started(scene_path: String)
signal transition_finished(scene_path: String)

const LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/LevelCatalog.gd")
const LoadingScreen = preload("res://game/scenes/loading/LoadingScreen.gd")
const LEVEL_READY_LIMIT := 12.0     # s; only a safety net: a first start on a slow phone compiles for seconds
const LAUNCH_MAX_MS := 10000        # safety net for the launch loading
const LAUNCH_MENU_SHARE := 0.4      # of the bar at launch; the rest is the next level

# PDF §5 + §6: Dictionary cache — O(1) lookup, resource held in memory only
var _preloaded: Dictionary = {}
var _preloading: Dictionary = {}   # paths preload_scene() is still loading
var _scripts: Dictionary = {}      # path -> script; a scene's path -> null: looked through (_load_scripts_of)
var _loading:   bool       = false
var _launching: bool       = true    # the first scene of the session is still to come
## While this is on, the loading screen of the launch waits with its bar part full: the terms lie on it (Home._ask_terms).
var launch_held := false
var _logger: Node
var _registry: Node

@export var loading_screen_scene: PackedScene = preload("res://game/scenes/loading/LoadingScreen.tscn")
@export var catalog: LevelCatalog = preload("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
## Fade in duration for the dark gothic transition curtain (seconds).
@export var fade_in_time: float = 0.2
## Fade out duration revealing the prepared gameplay frame (seconds).
@export var fade_out_time: float = 0.25
## The loading screen at launch stays at least this long (seconds), so it never just flashes past.
@export var launch_min_time: float = 1.5

var _loading_screen: LoadingScreen = null

func _get_or_create_loading_screen() -> LoadingScreen:
	if _loading_screen != null and is_instance_valid(_loading_screen):
		return _loading_screen
	if loading_screen_scene == null:
		return null
	_loading_screen = loading_screen_scene.instantiate() as LoadingScreen
	if is_inside_tree():
		add_child.call_deferred(_loading_screen)
	elif get_tree() and get_tree().root:
		get_tree().root.add_child.call_deferred(_loading_screen)
	return _loading_screen

func configure(logger: Node, registry: Node = null) -> void:
	_logger = logger
	_registry = registry

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # a transition must finish even if the new scene pauses
	if loading_screen_scene != null and _loading_screen == null:
		_loading_screen = loading_screen_scene.instantiate() as LoadingScreen
		add_child.call_deferred(_loading_screen)

# ── PDF §5: Preload API ────────────────────────────────────────────────────
# Call this from a loading screen to warm up the next scene.
# Stores the PackedScene resource without touching the scene tree.

func preload_scene(path: String) -> void:
	if _preloaded.has(path) or _preloading.has(path):
		return  # PDF §6: already cached, skip the request
	_load_scripts_of(path)
	if ResourceLoader.load_threaded_request(path) != OK:
		if _logger:
			_logger.error("SceneManager: preload request refused", { "path": path })
		return
	_preloading[path] = true
	# Poll until loaded, then store — runs async on the background thread
	while true:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(path)
			if not _preloading.erase(path):
				return   # another scene was opened meanwhile: let it go
			_preloaded[path] = res
			if _logger:
				_logger.info("SceneManager: preloaded", { "path": path })
			return
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_preloading.erase(path)
			if _logger:
				_logger.error("SceneManager: preload failed", { "path": path })
			return
		await get_tree().process_frame

# ── Main navigation ────────────────────────────────────────────────────────

func go_to(scene_path: String) -> void:
	if _loading:
		if _logger:
			_logger.warn("SceneManager: already loading")
		return

	_loading = true
	var launching := _launching
	_launching = false
	var shown_at := Time.get_ticks_msec()
	_trace("go_to: path=%s" % [scene_path])
	transition_started.emit(scene_path)
	if _logger:
		_logger.info("SceneManager: going to", { "path": scene_path })

	var loader := _get_or_create_loading_screen()
	if loader:
		if not loader.is_node_ready():   # not just in the tree: its _ready() hides it, so at launch it never showed
			_trace("awaiting loader ready")
			await loader.ready
		var num_str := tr("LOADING")
		var name_str := ""
		var picture: Texture2D = null
		if catalog:
			var entry := catalog.get_entry_by_scene(scene_path)
			if entry:
				var idx := catalog.get_index_by_scene(scene_path)
				num_str = tr("LEVEL %d") % (idx + 1)
				name_str = entry.display_name
				picture = entry.thumbnail
		loader.set_level_info(num_str, name_str, picture)
		_trace("loader fading in...")
		await loader.fade_in(0.0 if launching else fade_in_time)   # at launch it follows the GameWise splash (Project Settings > Boot Splash)
		_trace("loader faded in")

	# Clear any panels on UIManager behind the loading screen so menus don't linger
	var ui: UIManager = null
	if _registry:
		ui = _registry.get_service(&"ui") as UIManager
	if ui:
		ui.clear_all()

	# PDF §5: use cached resource if available, else load async
	var packed: PackedScene
	while _preloading.has(scene_path):   # Home is still preloading it: wait for that one request
		await get_tree().process_frame
	# Whatever else was preloaded isn't wanted any more; kept, it held 200 MB for the whole session.
	for path: String in _preloaded.keys():
		if path != scene_path:
			_preloaded.erase(path)
	_preloading.clear()
	if _preloaded.has(scene_path):
		packed = _preloaded[scene_path]          # O(1) — no disk hit
		_preloaded.erase(scene_path)             # free the cache slot
		_trace("using preloaded resource")
		if _logger:
			_logger.debug("SceneManager: using preloaded resource")
	else:
		packed = await _load_async(scene_path, loader, LAUNCH_MENU_SHARE if launching else 1.0)  # fallback threaded load

	if packed == null:
		_loading = false
		if loader:
			await loader.fade_out(0.1)
		if _logger:
			_logger.error("Scene load failed", { "path": scene_path })
		return

	var old_scene := get_tree().current_scene
	_trace("calling change_scene_to_packed")
	var change_err := get_tree().change_scene_to_packed(packed)
	_trace("change_scene_to_packed returned %d" % [change_err])
	if change_err != OK:
		_loading = false
		if loader:
			await loader.fade_out(0.1)
		return

	# Robustly wait until the tree actually mounts the new scene (not old_scene or null)
	var wait_frames := 0
	while (get_tree().current_scene == old_scene or get_tree().current_scene == null) and wait_frames < 60:
		await get_tree().process_frame
		wait_frames += 1

	var cur_scene := get_tree().current_scene
	_trace("scene swapped. cur_scene=%s (waited %d frames)" % [cur_scene.name if cur_scene else "null", wait_frames])
	_auto_inject_scene(cur_scene)

	# If the target scene is a level with ShadowRunFeature, wait for its warm-up and shade grid build
	var feature: Node = null
	if cur_scene:
		feature = cur_scene.find_child("ShadowRunFeature", true, false)
	_trace("feature found=%s" % [feature != null])
	if feature and feature.has_signal("level_ready"):
		var already_ready: bool = feature.has_method("is_ready") and feature.is_ready()
		_trace("feature is_ready=%s" % [already_ready])
		if not already_ready:
			var timer := get_tree().create_timer(LEVEL_READY_LIMIT)
			var ready_box := [false]
			var on_ready_cb := func() -> void:
				ready_box[0] = true
				_trace("level_ready signal received!")
			feature.level_ready.connect(on_ready_cb, CONNECT_ONE_SHOT)
			while not ready_box[0] and timer.time_left > 0.0:
				await get_tree().process_frame
			if not ready_box[0] and _logger:
				_logger.warn("SceneManager: timed out waiting for level_ready, going on")

	if launching:
		await _finish_launch(loader, shown_at)

	# Ensure at least one fully composed frame renders behind the loading screen
	await get_tree().process_frame
	_trace("fading out loader...")

	if loader:
		await loader.fade_out(fade_out_time)
	_trace("transition completed!")

	_loading = false
	transition_finished.emit(scene_path)

## The menu asks for the next level while it opens. Loaded under the loading screen, the menu moves freely
## from its first frame and Play opens at once.
func _finish_launch(loader: LoadingScreen, shown_at: int) -> void:
	if launch_held and loader:
		loader.set_progress(LAUNCH_MENU_SHARE)
		loader.set_under_sheet(true)
		while launch_held:   # the next level goes on loading meanwhile
			await get_tree().process_frame
		loader.set_under_sheet(false)
		shown_at = Time.get_ticks_msec()   # from here the bar fills as at every other launch
	var shown := LAUNCH_MENU_SHARE
	var progress: Array = []
	var minimum := launch_min_time * 1000.0
	while true:
		var time := Time.get_ticks_msec() - shown_at
		if time > LAUNCH_MAX_MS or (_preloading.is_empty() and time >= minimum):
			break
		var part := 1.0
		for path: String in _preloading:
			ResourceLoader.load_threaded_get_status(path, progress)
			part = progress[0]
		shown = maxf(shown, lerpf(LAUNCH_MENU_SHARE, 1.0, minf(part, time / minimum)))
		if loader:
			loader.set_progress(shown)
		await get_tree().process_frame
	if loader:
		loader.set_progress(1.0)

## Load timings, at debug level: seen in debug builds, silent in a release.
func _trace(message: String) -> void:
	if _logger:
		_logger.debug("SceneManager: " + message, { "ms": Time.get_ticks_msec() })

func is_loading() -> bool:
	return _loading

func _auto_inject_scene(scene: Node) -> void:
	if not scene:
		return
	if not _registry:
		push_error("SceneManager: no ServiceRegistry, the scene gets no services")
		return

	_trace("_auto_inject_scene: injecting scene=%s" % [scene.name])
	if scene.has_method("inject_services"):
		_trace("_auto_inject_scene: injecting root %s" % [scene.name])
		scene.inject_services(_registry)

	var children := scene.find_children("*", "", true, false)
	_trace("_auto_inject_scene: found %d children" % [children.size()])
	for node in children:
		if node.has_method("inject_services"):
			_trace("_auto_inject_scene: injecting child %s" % [node.name])
			node.inject_services(_registry)


# ── Internals ──────────────────────────────────────────────────────────────

## Compiles the scripts a scene needs here, on the main thread, before the scene loads in the background.
## Godot 4.7.2 can hang for good when a background load compiles a script that preload()s a scene with a script of
## its own: it starts a second load for that scene, and each waits for the other (about 1 start in 20 on a busy PC).
func _load_scripts_of(path: String) -> void:
	if _scripts.has(path):
		return
	_scripts[path] = null
	for d in ResourceLoader.get_dependencies(path):
		var file := d.get_slice("::", 2) if d.contains("::") else d   # "uid::type::path"
		if file.get_extension() == "gd":
			_scripts[file] = load(file)
		elif file.get_extension() in ["tscn", "tres"]:
			_load_scripts_of(file)

func _load_async(path: String, loader: LoadingScreen = null, bar_share: float = 1.0) -> PackedScene:
	_load_scripts_of(path)
	_trace("_load_async: starting load_threaded_request for %s" % [path])
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		_trace("_load_async: load_threaded_request error: %s" % [error_string(err)])
	var progress: Array = []
	var polls: int = 0
	while true:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path, progress)
		polls += 1
		if loader and progress.size() > 0:
			loader.set_progress(progress[0] * bar_share)
		if polls % 30 == 1:
			_trace("_load_async: status=%d progress=%s" % [status, str(progress)])
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(path) as PackedScene
				_trace("_load_async: THREAD_LOAD_LOADED! res=%s" % [str(res)])
				return res
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_trace("_load_async: THREAD_LOAD_FAILED/INVALID status=%d" % [status])
				# INVALID also when Home's preload_scene() collected this request first: load it plainly.
				return ResourceLoader.load(path) as PackedScene
		await get_tree().process_frame
	return null
