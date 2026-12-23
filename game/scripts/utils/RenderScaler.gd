class_name RenderScaler
extends Node

## Fits the 3D picture's sharpness and the frame rate to the phone. ShadowRunFeature adds one per level
## on phones. It aims for 60 fps; a phone that can't hold that gets a steady 30 (which looks smoother than
## a rate wandering between 30 and 50, and keeps the phone cooler).
## calibrate() finds the setting once per session, behind the first loading curtain; nothing is saved. In play it
## only goes down: at a capped rate a quiet street looks like spare time, and a sharper picture then drops frames
## in the action. There is no way back, so slowness has to last: every window adds how late it was to a debt,
## on-time windows pay it off, and only a full debt changes anything. (A 0.15 s hiccup used to halve the rate for
## the rest of the session.)
## Only frame times are used: GPU timings mislead, a capped phone lowers its clock until every frame looks busy.
## UI is always drawn at full sharpness.

const SCALES: Array[float] = [0.44, 0.48, 0.52, 0.56, 0.6, 0.66, 0.72, 0.8]
const START := 4               # index in SCALES: 0.6, the sharpest picture at 30 fps
const WINDOW := 0.75           # s of play per decision
const HOPELESS_60_MS := 23.0   # slower than this, not even the smallest picture will reach 60
const DEBT_LIMIT := 0.5        # 5 s at 18.7 ms, 3 s at 20 ms or 1.5 s at 22 ms and slower
const CALIBRATE_FRAMES := 10
const CALIBRATE_MAX_MS := 2500

static var fps_goal: int = 60
static var level: int = START        # index in SCALES
static var _calibrated: bool = false

var is_playing: Callable             # () -> bool: only then are frames counted
var _time := 0.0
var _frames := 0
var _debt := 0.0                     # lateness not yet made up for, in frames per frame
var _skip := 1.0                     # s to ignore: loading, a scale just changed

func setup(playing: Callable) -> void:
	is_playing = playing
	_apply()

## Once per session, behind the loading curtain with the widest view on screen: settles the frame rate and
## sharpness before the player sees a frame, not during the opening flight. It climbs from the smallest picture
## for as long as 60 fps holds; a step is too slow only when it is late twice running. Frames come later here
## than in play (Realme 6 Pro: 17.5-23 ms, then a steady 16.7), so 30 fps is chosen here only for a phone far
## from 60; anything closer is left to decide().
func calibrate() -> void:
	if _calibrated:
		return
	_calibrated = true
	var end := Time.get_ticks_msec() + CALIBRATE_MAX_MS
	var held := 0
	var late := 0
	var fastest := INF   # ms with the smallest picture
	level = 0
	while late < 2 and Time.get_ticks_msec() < end:
		_apply()
		var ms: float = await _measure()
		if level == 0:
			fastest = minf(fastest, ms)
		if ms > 1000.0 / fps_goal * 1.05:
			late += 1
			continue
		late = 0
		held = level
		if level == SCALES.size() - 1:
			break
		level += 1
	level = held
	if fastest > HOPELESS_60_MS:
		fps_goal = 30
		level = START
	_apply()

## Average ms of a few frames at the setting just applied.
func _measure() -> float:
	for k in 3:   # the frames in which it takes hold
		await get_tree().process_frame
	var from := Time.get_ticks_usec()
	for k in CALIBRATE_FRAMES:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 1000.0 / CALIBRATE_FRAMES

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

## One decision from the average frame time (ms) of the last window. Separate from _process for the test.
func decide(ms: float) -> void:
	var goal := 1000.0 / fps_goal
	_debt = maxf(_debt + clampf(ms / goal - 1.05, -0.05, 0.25), 0.0)
	if _debt < DEBT_LIMIT:
		return
	_debt = 0.0
	if level > 0:
		level = maxi(level - (2 if ms > goal * 1.3 else 1), 0)
	elif fps_goal == 60:
		fps_goal = 30
		level = START

func _apply() -> void:
	Engine.max_fps = 30 if fps_goal == 30 else 0
	get_viewport().scaling_3d_scale = SCALES[level]
