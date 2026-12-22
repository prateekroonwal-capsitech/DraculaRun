class_name RenderScaler
extends Node

## Fits the 3D picture's sharpness and the frame rate to the phone. ShadowRunFeature adds one per level
## on phones. It aims for 60 fps; a phone that can't hold that gets a steady 30 (which looks smoother than
## a rate wandering between 30 and 50, and keeps the phone cooler), never sharper than START: at a capped
## rate a quiet street looks like spare time, and the sharper picture then dropped frames in the action.
## Only frame times are used: GPU timings mislead, a capped phone lowers its clock until every frame looks busy.
## The result is kept for the session and saved, so only the first level ever is spent finding it. UI is
## always drawn at full sharpness.

const SCALES: Array[float] = [0.44, 0.48, 0.52, 0.56, 0.6, 0.66, 0.72, 0.8]
const START := 4               # index in SCALES: 0.6
const WINDOW := 0.75           # s of play per decision
const HOPELESS_60_MS := 23.0   # slower than this at the start scale: even the smallest picture won't reach 60
const CALM_BEFORE_UP := 12     # good windows in a row before a sharper picture is tried
const SAVE_KEY := "render_profile"

static var fps_goal: int = 60
static var level: int = START        # index in SCALES
static var ceiling: int = 7          # sharpest step not yet proven too slow
static var _known: bool = false

var is_playing: Callable             # () -> bool: only then are frames counted
var _save: SaveManager
var _time := 0.0
var _frames := 0
var _good := 0
var _skip := 1.0                     # s to ignore: loading, a scale just changed

func setup(save: SaveManager, playing: Callable) -> void:
	_save = save
	is_playing = playing
	if not _known and _save:
		var kept: Variant = _save.get_value(SAVE_KEY, null)
		if kept is Dictionary:
			fps_goal = 30 if int(kept.get("fps", 60)) == 30 else 60
			level = clampi(int(kept.get("scale", START)), 0, START if fps_goal == 30 else SCALES.size() - 1)
			ceiling = START if fps_goal == 30 else SCALES.size() - 1
		_known = true
	_apply()

func _exit_tree() -> void:
	Engine.max_fps = 0   # the menu has no 3D: full rate there

func _process(delta: float) -> void:
	if not is_playing.is_valid() or not is_playing.call():
		_time = 0.0
		_frames = 0
		_skip = maxf(_skip, 0.5)
		return
	if _skip > 0.0:
		_skip -= delta
		return
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return
	var before := [fps_goal, level]
	decide(_time / _frames * 1000.0)
	_time = 0.0
	_frames = 0
	if before != [fps_goal, level]:
		_skip = 0.4
		_apply()
		if _save:
			_save.set_value(SAVE_KEY, {"fps": fps_goal, "scale": level})

## One decision from the average frame time (ms) of the last window. Separate from _process for the test.
func decide(ms: float) -> void:
	var goal := 1000.0 / fps_goal
	if ms > goal * 1.05:
		_good = 0
		if fps_goal == 60 and (level == 0 or (level >= START and ms > HOPELESS_60_MS)):
			fps_goal = 30
			level = START
			ceiling = START
		elif level > 0:
			ceiling = level - 1   # this one is too slow here: don't come back to it
			level -= 2 if ms > goal * 1.3 and level > 1 else 1
		return
	_good += 1
	if _good >= CALM_BEFORE_UP and level < ceiling:
		_good = 0
		level += 1

func _apply() -> void:
	Engine.max_fps = 30 if fps_goal == 30 else 0
	get_viewport().scaling_3d_scale = SCALES[level]
