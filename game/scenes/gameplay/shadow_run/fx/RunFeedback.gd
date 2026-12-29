class_name RunFeedback
extends Node

## RunFeedback — the village answers the player: what he hears, sees and feels when he does something in a level.
## ShadowRunFeature owns one per level (RunFeedback.tscn) and tells it what happens; nothing here changes the game.
##   * Small things get small answers, only a win gets everything.
##   * Every sound also has something to see: many people play without sound.
##   * The balance is in the sound files (tools/make_sounds.py), so they all play at about 0 dB.

## G major, like the music: the steps (in semitones) the sun's notes climb, and the three moons of a win.
const SUN_NOTES: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16]
const MOON_NOTES: Array[int] = [12, 16, 19]
const SILENT_DB := -60.0
const DUST := Color(0.95, 0.95, 1.2, 0.8)
const SMOKE := Color(1.9, 2.1, 3.0, 1.3)
const TENSE := [VillagerController.State.SUSPICIOUS, VillagerController.State.ALERT, VillagerController.State.CHASE,
	VillagerController.State.ATTACK, VillagerController.State.SEARCH]

@export_group("Loops")
@export var stone: AudioStreamPlayer
@export var hiss: AudioStreamPlayer
@export var strings: AudioStreamPlayer
@export_group("Sounds")
@export var music: AudioStream
@export var steps: AudioStream
@export var cloak: AudioStream
@export var tss: AudioStream
@export var sigh: AudioStream
@export var note: AudioStream
@export var chime: AudioStream
@export var creak: AudioStream
@export var rattle: AudioStream
@export var win_tune: AudioStream
@export var wings: AudioStream
@export var caw: AudioStream
@export var shutter: AudioStream
@export var guard_steps: AudioStream
@export var hm: AudioStream
@export var snore: AudioStream
@export var clank: AudioStream
@export var blood: AudioStream
## His eyes, looking out of the place he hides in.
@export var eyes: Sprite3D
@export_group("Feel")
## So far away (m) a guard's steps are heard, before he is seen.
@export var guard_heard: float = 14.0
## The music in a level: quieter than on the map, so that the steps are heard.
@export var music_db: float = -6.0
## A note and a notch you can feel every this many degrees the sun turns (at most one each 0.08 s).
@export var tick_degrees: float = 6.0
## So many new cells (0.4 m) count as a new place to go, when they lie this many cells from the old ones.
@export var new_ground_cells: int = 25
@export var new_ground_margin: int = 3
## Seconds before he shies back from the sun again.
@export var edge_cooldown: float = 1.2

var _level: ShadowLevel
var _dracula: DraculaController
var _sun: SunRig
var _sensor: ShadowSensor
var _guards: Array[VillagerController] = []
var _audio: AudioManager
var _haptics: HapticsManager
var _fx: FeedbackFX
var _clock := 0.0
var _foot := -1
var _last_step := 0.0
var _running := false
var _sun_held := false
var _sun_at := Vector2.ZERO
var _tick_from := Vector2.ZERO
var _last_note := 0.0
var _stone_level := 0.0
var _hiss_level := 0.0
var _burnt := 0.0          # the worst exposure since he last stood safe
var _safe_for := 0.0
var _edge_ready := true
var _edge_again := 0.0
var _tense_left := 0.0
var _tense := false
var _strings_tween: Tween
var _guard_foot: Dictionary[VillagerController, int] = {}
var _hm_again := 0.0
var _blink: Tween
# New ground after a sun turn: looked up on a second thread.
var _look := false          # the thumb let go: tell him if there is somewhere new to go
var _task := -1
var _tell := false
var _known := PackedByteArray()
var _now := PackedByteArray()
var _found := PackedInt32Array()
# The house whose lights go out as he passes.
var _houses: Array[Node3D] = []
var _house: Node3D
var _houses_left := 2
var _dark_at := Vector3.ZERO

func setup(level: ShadowLevel, dracula: DraculaController, sun: SunRig, sensor: ShadowSensor, guards: Array[VillagerController],
		audio: AudioManager, haptics: HapticsManager, fx: FeedbackFX) -> void:
	_level = level
	_dracula = dracula
	_sun = sun
	_sensor = sensor
	_guards = guards
	_audio = audio
	_haptics = haptics
	_fx = fx
	_sun_at = Vector2(sun.azimuth, sun.elevation)
	level.goal.swung.connect(func(open: bool) -> void:
		if open:
			_play(creak))
	level.goal.rattled.connect(_play.bind(rattle))
	level.goal.unlocked.connect(_play.bind(clank))
	for g in guards:
		g.state_changed.connect(_on_guard)
	for crow in level.find_children("*", "Crow"):
		(crow as Crow).flew.connect(func() -> void:
			_play(caw, -4.0)
			_play(wings, -8.0))
	for thing: PassBy in level.find_children("*", "PassBy"):
		thing.noticed.connect(_play.bind(thing.sound))
	for mesh in level.building_meshes():
		if mesh.get_parent().name.begins_with("facade") or mesh.get_parent().name.begins_with("cottage"):
			_houses.append(mesh)
	_pick_house(8.0)
	if _audio:
		_audio.play_music(level.music if level.music else music, SILENT_DB)
		_audio.fade_music(music_db, 1.0)
	shade_exact()

func _exit_tree() -> void:
	_muffle(false)
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)

## True while he walks and hides; false in the intro, in the pause, at the win and at his death.
func set_playing(on: bool) -> void:
	set_process(on)
	if not on:
		_stone_level = 0.0
		_hiss_level = 0.0
		stone.stop()
		hiss.stop()
		_set_tense(false)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	_clock += delta
	_walk_sounds()
	_sun_sounds(delta)
	_burn_sounds(delta)
	_tension(delta)
	_guard_sounds()
	_pass_house()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_ground_found()

# ── Him ───────────────────────────────────────────────────────────────────

func _walk_sounds() -> void:
	var speed := _dracula.get_cur_speed()
	var stride := _dracula.body_visual.stride()
	var foot := int(stride * 2.0) if stride >= 0.0 and speed > 0.4 else -1
	if foot != _foot and foot >= 0 and _clock - _last_step > 0.14:
		_last_step = _clock
		_play(steps, lerpf(-8.0, 0.0, clampf(speed / _dracula.run_speed, 0.0, 1.0)))
	_foot = foot
	var running := speed > _dracula.run_speed * 0.6
	if running and not _running:
		_play(cloak)
		if _fx:
			_fx.puff_at(_dracula.global_position + Vector3.UP * 0.1, DUST)
	_running = running
	if speed > 1.0:
		_edge_ready = true

## He stands where his shade ends and the stick still points on: into the sun, he shies back (once, until he has walked again).
func at_edge(push: Vector2) -> void:
	if not _edge_ready or _clock < _edge_again or not _sun_ahead(push):
		return
	_edge_ready = false
	_edge_again = _clock + edge_cooldown
	_dracula.shy_back()
	_play(tss)
	if _fx:
		_fx.puff_at(_dracula.global_position + Vector3(push.x * 0.4, 1.2, push.y * 0.4), SMOKE)
	if _haptics:
		_haptics.light()

func _sun_ahead(push: Vector2) -> bool:
	var grid := _level.grid
	var ahead := Vector3(push.x, 0.0, push.y).normalized() * grid.cell_size
	for k in range(1, 4):
		var c := grid.cell_at(_dracula.global_position + ahead * k)
		if not grid.in_bounds(c) or grid.is_solid(c):
			return false   # a wall, not the sun
		if not grid.is_shaded(c):
			return true
	return false

func _burn_sounds(delta: float) -> void:
	var burning := _sensor.exposure_fraction > 0.0 and _sensor.exposure > 0.5
	_hiss_level = move_toward(_hiss_level, 0.25 + 0.75 * _sensor.exposure / 100.0 if burning else 0.0, delta * 3.0)
	_loop(hiss, _hiss_level, 0.9 + 0.25 * _hiss_level)
	if burning:
		_burnt = maxf(_burnt, _sensor.exposure)
		_safe_for = 0.0
		return
	_safe_for += delta
	if _burnt > 0.0 and _safe_for > 0.3:
		if _burnt > 25.0:
			_play(sigh)
		_burnt = 0.0

# ── The sun ───────────────────────────────────────────────────────────────

func hold_sun(on: bool) -> void:
	_sun_held = on
	_tick_from = Vector2(_sun.azimuth, _sun.elevation)
	if not on:
		_look = true

## A stone slides as fast as the sun turns; the notes climb with the shadows, from left to right.
func _sun_sounds(delta: float) -> void:
	var at := Vector2(_sun.azimuth, _sun.elevation)
	var want := clampf(at.distance_to(_sun_at) / maxf(delta, 0.001) / 60.0, 0.0, 1.0) * (0.4 if _level.auto_sun else 1.0)
	_sun_at = at
	_stone_level = lerpf(_stone_level, want, 1.0 - exp(-delta * (16.0 if want > _stone_level else 8.0)))
	_loop(stone, _stone_level, 0.85 + 0.35 * _stone_level)
	if not _sun_held or _level.auto_sun or at.distance_to(_tick_from) < tick_degrees or _clock - _last_note < 0.08:
		return
	_tick_from = at
	_last_note = _clock
	var k := inverse_lerp(_sun.azimuth_max, _sun.azimuth_min, at.x)
	_play(note, -3.0, _semitones(SUN_NOTES[clampi(int(k * SUN_NOTES.size()), 0, SUN_NOTES.size() - 1)]))
	if _haptics:
		_haptics.tick()

## The shade is exact again. After a turn of the sun: is there somewhere new to go? Only once the thumb has let go: while it
## slides, a chime would give the answer away. The whole map is searched (10 to 46 ms on a PC), so on a second thread.
func shade_exact() -> void:
	if _task >= 0 or (not _known.is_empty() and not _look) or _level.auto_sun:
		return
	var grid := _level.grid
	var from := grid.nearest_walkable(grid.cell_at(_dracula.global_position), 1)
	if not grid.in_bounds(from):
		return
	_tell = _look
	_look = false
	_task = WorkerThreadPool.add_task(_search.bind(grid.open_cells(), from, _known), false, "new ground")

func _search(open: PackedByteArray, from: Vector2i, known: PackedByteArray) -> void:
	var grid := _level.grid
	_now = grid.region_over(open, from)
	_found = PackedInt32Array()
	if known.is_empty():
		return
	for i in _now.size():
		if _now[i] != 0 and known[i] == 0 and not _is_near(known, i, grid.cols):
			_found.append(i)

## Is one of the cells within new_ground_margin of cell i set? (The rim of a shadow that only moved a little is nothing new.)
func _is_near(cells: PackedByteArray, i: int, cols: int) -> bool:
	for dy in range(-new_ground_margin, new_ground_margin + 1):
		var row := i + dy * cols
		if row < 0 or row >= cells.size():
			continue
		for dx in range(maxi(-new_ground_margin, -(i % cols)), mini(new_ground_margin, cols - 1 - i % cols) + 1):
			if cells[row + dx] != 0:
				return true
	return false

func _ground_found() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_known = _now
	if not _tell or _sun_held or _found.size() < new_ground_cells:
		return
	# The light runs to the farthest new cell on screen, else to the nearest one.
	var grid := _level.grid
	var here := _dracula.global_position
	var best := Vector2i(-1, -1)
	var best_score := -INF
	for i in _found:
		@warning_ignore("integer_division")
		var c := Vector2i(i % grid.cols, i / grid.cols)
		var d := grid.cell_center(c).distance_to(here)
		var score := d if d < 9.0 else -d
		if score > best_score:
			best = c
			best_score = score
	var from := grid.nearest_walkable(grid.cell_at(here), 1)
	if not grid.in_bounds(from) or not grid.is_walkable(best):
		return
	var path := grid.find_path(from, best, true)
	if path.is_empty():
		return
	_play(chime)
	if _haptics:
		_haptics.light()
	if _fx:
		var way := PackedVector3Array([here])
		way.append_array(grid.smooth_path(here, path.cells, path.hops).points)
		_fx.run_along(way, 0.9)

# ── The guards, hiding ────────────────────────────────────────────────────

func _on_guard(guard: VillagerController, state: VillagerController.State) -> void:
	if state == VillagerController.State.SUSPICIOUS and _clock >= _hm_again and is_processing():
		_hm_again = _clock + 2.0
		_play(hm, _far(guard) * 0.4)

## The nearer a guard, the louder his boots; one who was bitten snores. On the street's bus: dull when heard from the hay.
func _guard_sounds() -> void:
	for g in _guards:
		var clip := g.anim.current_animation
		var foot := -1
		if clip == "Walk" or clip == "Run":
			foot = int(g.anim.current_animation_position / g.anim.current_animation_length * 2.0)
		elif clip == "Lying" and not g.stars.visible:
			foot = 2 + int((g.time_in_state() - g.stars_time) / 3.2)
		if foot == _guard_foot.get(g, -1):
			continue
		_guard_foot[g] = foot
		var db := _far(g)
		if foot >= 0 and db > -24.0:
			_play(guard_steps if foot < 2 else snore, db, 1.0, &"Ambience")

## 0 dB beside him, -24 dB (not played) from guard_heard metres on.
func _far(guard: VillagerController) -> float:
	return -24.0 * minf(guard.global_position.distance_to(_dracula.global_position) / guard_heard, 1.0)

## He dives into a hiding place or comes out: it rustles or knocks, his eyes look out of it, and in there the street sounds dull.
func hid(spot: HideSpot, inside: bool) -> void:
	_play(spot.sound)
	if _haptics:
		_haptics.light()
	_muffle(inside)
	eyes.visible = inside
	if _blink:
		_blink.kill()
	if not inside:
		return
	eyes.global_position = spot.global_position + Vector3(0.0, 0.7, 0.7)
	eyes.scale.y = 0.05
	_blink = create_tween().set_loops()
	_blink.tween_property(eyes, "scale:y", 1.0, 0.1)
	_blink.tween_interval(1.9)
	_blink.tween_property(eyes, "scale:y", 0.05, 0.07)

## The low-pass filter on the music and the street (default_bus_layout.tres).
func _muffle(on: bool) -> void:
	for bus: StringName in [&"Music", &"Ambience"]:
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus), 0, on)

# ── The street ────────────────────────────────────────────────────────────

## One house on his way, at least `ahead` metres from here, has all its lights on.
func _pick_house(ahead: float) -> void:
	_house = null
	var way := 0.0
	var rail := _level.camera_rail
	for i in range(_nearest_on(rail) + 1, rail.size()):
		way += rail[i].distance_to(rail[i - 1])
		if way < ahead:
			continue
		for h in _houses:
			if _beside(h, rail[i]):
				_house = h
				_light_house(true)
				return
	RenderingServer.global_shader_parameter_set(&"watched_house", Vector4.ZERO)

func _nearest_on(rail: PackedVector3Array) -> int:
	var best := 0
	for i in rail.size():
		if rail[i].distance_squared_to(_dracula.global_position) < rail[best].distance_squared_to(_dracula.global_position):
			best = i
	return best

## Near `at` and still ahead of him on the screen (north).
func _beside(house: Node3D, at: Vector3) -> bool:
	var to := house.global_position - at
	return to.z < -1.0 and Vector2(to.x, to.z).length() < 6.5

## He comes past and the lights go out: somebody saw a shadow move. Two houses a level.
func _pass_house() -> void:
	if _house and _beside(_house, _dracula.global_position):
		_light_house(false)
		_play(shutter)
		_houses.erase(_house)
		_house = null
		_houses_left -= 1
		_dark_at = _dracula.global_position
	elif _house == null and _houses_left > 0 and _houses_left < 2 and _dracula.global_position.distance_to(_dark_at) > 12.0:
		_pick_house(8.0)   # the first one is far behind him: nobody sees its lights come back

func _light_house(on: bool) -> void:
	RenderingServer.global_shader_parameter_set(&"watched_house", Vector4(_house.global_position.x, _house.global_position.z, 1.0, float(on)))

## Plucked strings instead of the music box while a guard is after him or he burns.
func _tension(delta: float) -> void:
	if _sensor.exposure > 8.0 and _sensor.exposure_fraction > 0.0 or _guards.any(func(g: VillagerController) -> bool: return g.state in TENSE):
		_tense_left = 1.5
	_tense_left -= delta
	_set_tense(_tense_left > 0.0)

func _set_tense(on: bool) -> void:
	if on == _tense:
		return
	_tense = on
	if _strings_tween:
		_strings_tween.kill()
	_strings_tween = create_tween()
	if on:
		if not strings.playing:
			strings.volume_db = SILENT_DB
			strings.play()
		_strings_tween.tween_property(strings, "volume_db", 0.0, 0.25)
	else:
		_strings_tween.tween_property(strings, "volume_db", SILENT_DB, 1.2)
		_strings_tween.tween_callback(strings.stop)
	if _audio:
		_audio.fade_music(SILENT_DB if on else music_db, 0.3 if on else 2.0)

## He bursts into bats and flies over the sun.
func flew() -> void:
	_play(cloak)
	_play(wings, -4.0)

# ── The win ───────────────────────────────────────────────────────────────

## The door has shut behind him: bats burst out of the crypt, and the tune.
func win() -> void:
	var bats := _dracula.bats
	bats.global_position = _level.goal.door_position() + _level.goal.global_basis.z * 0.4 + Vector3.UP * 1.4
	bats.direction = _level.goal.global_basis.z + Vector3.UP * 0.8
	bats.restart()
	_play(wings, -3.0)
	_play(win_tune, -3.0)
	if _audio:
		_audio.fade_music(SILENT_DB, 0.15)
		create_tween().tween_callback(_audio.fade_music.bind(music_db, 2.5)).set_delay(2.6)

## Each moon on the panel sounds a note higher than the one before.
func moon(i: int) -> void:
	_play(note, 2.0, _semitones(MOON_NOTES[mini(i, MOON_NOTES.size() - 1)]))
	if _haptics:
		_haptics.light()

## A drop of blood; each one in a run sounds a step higher than the one before (`nth` = 0 for the first).
func drop(nth: int) -> void:
	_play(blood, 0.0, _semitones(SUN_NOTES[mini(nth, SUN_NOTES.size() - 1)]))
	if _haptics:
		_haptics.light()

# ── Playing ───────────────────────────────────────────────────────────────

func _play(sound: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, bus: StringName = &"SFX") -> void:
	if _audio:
		_audio.play_sfx(sound, volume_db, pitch, bus)

## A loop as loud as `level` (0..1); it only runs while it can be heard.
func _loop(player: AudioStreamPlayer, level: float, pitch: float) -> void:
	if level < 0.02:
		player.stop()
		return
	player.volume_linear = level
	player.pitch_scale = pitch
	if not player.playing:
		player.play(randf() * player.stream.get_length())

static func _semitones(n: int) -> float:
	return pow(2.0, n / 12.0)
