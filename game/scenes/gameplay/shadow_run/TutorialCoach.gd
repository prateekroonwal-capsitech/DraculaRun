class_name TutorialCoach
extends Node

## TutorialCoach — guides the player through whatever is new in a level (ShadowLevel.guide, until
## the level is first completed). Created by ShadowRunFeature in every level.
##
## Two kinds of guide entries:
##   main steps, one after another, each with a line of text and a pointer (finger or arrow):
##     "sun"   slide the shadows (thumb on the right half; the sun refuses angles that would burn him)
##     "move"  walk 3 m (finger up on the side that walks)
##     "key"   find every key (arrow to the nearest one)
##     "crypt" reach the crypt (arrow to the door), after the keys
##     "goal"  reach the crypt (arrow to the door), in a level without keys
##     "shade" go round the sunlit patches, up to the one that has to be covered (sun_lesson_point)
##     "auto"  reach the crypt, with a line about the moving sun
##   tips, shown once when their thing comes near, then the main step's line returns:
##     "guard" a villager, "gate" a shut SunGate, "bite" a villager he could bite,
##     "fly" with the bat of a bite he could fly from here (added by itself, until he has flown once),
##     "hop" a strip of sun he can hop to another shadow, "hide_timer" he is in a timed hiding
##     spot, "shadow_follow" a villager whose shadow he could walk in
## "help" instead of all that, after a few lost tries (Game Over sheet, "Show me the way"): spot after spot, an arrow
## to the place and the glove for the sun, as LevelHelp says.
## Pausable: it waits while the act card or the pause panel is open.

const FINGER := preload("res://game/assets/sprites/single/ui/tutorial/finger.png")
const ARROW := preload("res://game/assets/sprites/single/ui/tutorial/arrow.png")
const FINGER_TIP := Vector2(46, 10)     # fingertip inside finger.svg (px)
const WALK_DONE_M := 3.0
const LESSON_NEAR_M := 10.0             # "shade" ends this close to the patch he has to cover
const TEXT := {   # two short lines each: they must fit the hint panel on a phone (LaterTipsCheck)
	"sun": "Slide your thumb on the right side.\nThe shadows follow it.",
	"sun_spot": "Slide your thumb on the right side.\nPull the shadow over the bright patch.",
	"sun_strip": "Slide the sun on the strip below\nuntil the bright patch is dark.",
	"move": "Drag on the left side to walk.\nStay in the shadow: sunlight burns!",
	"key": "The crypt is locked. Find the key.\nSlide down to make shadows longer.",
	"key_first": "The crypt is locked.\nFollow the arrow to the key.",
	"crypt": "You have the key!\nNow go to the crypt door.",
	"goal": "Walk to the crypt door.\nStay in the shadow all the way.",
	"goal_sun": "Walk to the crypt door.\nSlide the shadows over any light.",
	"shade": "Sunlight burns!\nGo round the bright patches.",
	"auto": "Here the sun moves by itself.\nHide before the countdown ends.",
	"guard": "Stay out of the guard's yellow light.\nGo to the hay and tap Hide.",
	"gate": "The gate is shut.\nSlide the light onto the crystal.",
	"hop": "He can hop a narrow strip of sun.\nKeep pushing to the next shadow.",
	"run": "Push all the way: he runs over the sun.\nThen rest in the shade, he is smoking.",
	"fly": "Tap Fly: he flies over the sun\nto the ring on the ground.",
	"hide_timer": "You can't hide here for long.\nThe button counts the seconds.",
	"shadow_follow": "Guards cast shadows too.\nWalk behind him, in his shadow.",
	"bite": "Wait until he turns his back.\nThen stay close behind him to bite.",
	"help_walk": "Follow the arrow.\nStay in the shadow.",
	"help_turn": "Stand still and slide your thumb\nthe way the glove shows.",
	"help_hide": "Tap Hide.\nThe sun cannot reach him in there.",
	"help_wait": "Wait here in the shadow\nuntil the sun has moved.",
}
const HELP_NEAR_M := 1.6                # this close to the spot he goes the last steps by himself
const HELP_TURNED := 3.0                # degrees: the sun is where the help wants it
const HELP_EXACT := 1.0                 # degrees: the side way is short enough, now the long one
const HELP_LOST := 5.0                  # degrees: further off than this (LevelSolver.slack_steps) the way to the next spot may be lit
const TIPS: Array[String] = ["gate", "guard", "bite", "fly", "hop", "run", "hide_timer", "shadow_follow"]
const FLOWN_KEY := "has_flown"
const TIP_RANGE := {"guard": 20.0, "gate": 14.0, "bite": 7.0, "shadow_follow": 9.0}   # metres from Dracula
const TIP_TIME := 12.0                  # or until he has done it (_tip_done)
const HOP_LOOK_CELLS := 3               # how far from his feet a hoppable strip counts as "near"
## Arrow area: screen margins (left, top, right, bottom) clear of the hint, the dial and the edges.
const ARROW_MARGIN := Vector4(90, 330, 90, 620)

var _feature: ShadowRunFeature
var _steps: Array[String] = []          # main steps left, [0] = the current one
var _tips: Array[String] = []           # tips not shown yet
var _tip := ""                          # tip on screen now
var _tip_left := 0.0
var _resay := 0.0                       # > 0: another message is on screen; repeat ours when it is over
var _started := false
var _hop_spot: Marker3D                 # where the "hop" tip points: the far side of the strip
var _hop_i := 0                         # the cell near him where the last look for a strip ended
var _keys: Array[Node]                  # listed once: searching the level for them every frame cost a phone frames
var _gates: Array[Node]
var _gate_shown: bool = false
var _turns_at_step := 0
var _walk_from := Vector3.ZERO
var _finger: TextureRect
var _arrow: TextureRect
var _finger_tween: Tween
var _lesson_spot: Marker3D             # ShadowLevel.sun_lesson_point, the arrow's target in the "sun" step
var _sun_safe := false                 # the guide teaches the sun: no turn can burn him in this level
var _time := 0.0
var _help: LevelHelp
var help_step := 0                      # the spot of _help he goes to or stands on (the checkpoint keeps it)
var _help_way := 0                      # how far the sun is on its way there
var _help_fine := false                 # the way was not open yet: the sun has to be exact here
var _help_says := ""                    # the "help_..." line on screen
var help_sun := Vector2.INF             # where the glove wants the sun, INF = walk
var _help_mark: Marker3D

func setup(feature: ShadowRunFeature, guide: PackedStringArray, help: LevelHelp = null, from_step: int = 0) -> void:
	_feature = feature
	_help = help
	help_step = from_step
	if help:
		guide = ["help"]
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if help == null and feature.level.level_number >= feature.flight_from_level and not feature.has_flown():
		_tips.append("fly")
	set_process(not guide.is_empty() or not _tips.is_empty())
	if not is_processing():
		return
	for id in guide:
		(_tips if id in TIPS else _steps).append(id)
	_keys = feature.level.find_children("*", "CryptKey", true, false)
	_gates = feature.level.find_children("*", "SunGate", true, false)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_finger = _add_image(layer, FINGER)
	_arrow = _add_image(layer, ARROW)
	_arrow.pivot_offset = ARROW.get_size() * 0.5
	if feature.level.sun_lesson:
		_lesson_spot = Marker3D.new()
		feature.level.add_child(_lesson_spot)
		_lesson_spot.global_position = feature.level.sun_lesson_point
	_sun_safe = "sun" in _steps or help != null
	if help:
		_help_mark = Marker3D.new()
		feature.level.add_child(_help_mark)
	elif _sun_safe and _steps[0] != "sun":   # one thing at a time: the control comes with its lesson, the counter on a replay
		feature.hud.set_sun_locked(true, false)
		feature.hud.show_sun_turns(false)
	feature.level.goal.refused.connect(func() -> void: _resay = 3.0)

func _add_image(layer: CanvasLayer, tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	layer.add_child(r)
	return r

func current_step() -> String:
	return _tip if _tip != "" else (_steps[0] if not _steps.is_empty() else "")

func _process(delta: float) -> void:
	if _feature.state != ShadowRunFeature.LevelState.PLAYING or _feature.run_camera.is_intro_playing():
		_arrow.modulate.a = 0.0
		if _feature.state == ShadowRunFeature.LevelState.WON or _feature.state == ShadowRunFeature.LevelState.DEAD:
			_stop_finger()
		return
	_time += delta
	if not _started:
		_started = true
		if not _steps.is_empty():
			_begin_step()   # else the level's own hint stays
	if _resay > 0.0:
		_resay -= delta
		if _resay <= 0.0:
			_say()
	_update_tip(delta)
	if _help:
		_update_help()
	if _tip == "" and not _steps.is_empty() and _step_done():
		_steps.pop_front()
		_begin_step()
	_update_arrow()

func _begin_step() -> void:
	_stop_finger()
	_turns_at_step = _feature.sun_turns()
	_walk_from = _feature.dracula.global_position
	var id := current_step()
	_feature.sun_guard_enabled = _sun_safe
	if id == "sun":
		_feature.hud.set_sun_locked(false)
	_say()
	if id == "sun" or id == "move":
		_loop_finger()
	_help_says = ""

## Settings moved the controls: the line may name a side or the strip, so say it again.
func controls_changed() -> void:
	_resay = 0.01

func _say() -> void:
	_resay = 0.0
	var id := current_step()
	var key := id
	if id == "sun" and _feature.hud.active_sun_input() is SunControl:
		key = "sun_strip"
	elif id == "sun" and _lesson_spot:
		key = "sun_spot"
	elif id == "help":
		key = _help_says
	elif id == "goal" and _feature.level.sun_steerable:
		key = "goal_sun"
	elif id == "key" and _feature.level.elevation_max - _feature.level.elevation_min < 10.0:
		key = "key_first"   # the sun's height hardly moves here: up and down would do nothing
	var line: String = TEXT.get(key, "")
	if _feature.hud.get_joystick().left_handed:
		line = line.replace("left side", "other side").replace("right side", "left side").replace("other side", "right side")
	_feature.hud.show_hint(line, 600.0 if id != "" else 0.0)

func _step_done() -> bool:
	match _steps[0]:
		"sun":
			return _feature.sun_turns() > _turns_at_step and (_lesson_spot == null or _lesson_spot_shaded())
		"move":
			var p := _feature.dracula.global_position
			return Vector2(p.x - _walk_from.x, p.z - _walk_from.z).length() >= WALK_DONE_M
		"key":
			return _feature.level.goal.keys_left == 0
		"shade":
			return _lesson_spot != null and _lesson_spot.global_position.distance_to(_feature.dracula.global_position) <= LESSON_NEAR_M
	return false   # "crypt" / "goal" / "auto": the level ends

func _lesson_spot_shaded() -> bool:
	var g := _feature.level.grid
	return g.is_shaded(g.cell_at(_lesson_spot.global_position))

# ── Help ──

## Spot after spot: walk there, stand on it, turn the sun along its way, walk on.
func _update_help() -> void:
	var him := _feature.dracula
	var rig := _feature.sun_rig
	var spot := Vector3(_help.spots[help_step].x, him.global_position.y, _help.spots[help_step].y)
	var off := him.global_position.distance_to(spot)
	var hidden := _help.hides[help_step] != 0 and _feature.hidden_spot() != null and off < HELP_NEAR_M
	var on_it := hidden or (off < 0.45 and not him.is_moving())
	var way := _help.suns[help_step]
	var last := help_step == _help.spots.size() - 1
	_help_mark.global_position = spot
	help_sun = Vector2.INF
	var says := "help_walk"
	if last:
		says = "crypt" if not _keys.is_empty() else "help_walk"
	elif on_it and _help.hides[help_step] != 0 and not hidden:
		says = "help_hide"
	elif on_it and _help.holds[help_step] >= 0:
		says = "help_wait"
		var st := _feature.auto_sun_state()
		if st.key == _help.holds[help_step] and not st.moving:
			_next_help()
	elif on_it and _help_way == way.size():
		if rig.is_settled() and not _feature.level.grid.is_busy():
			if way.is_empty() or _help_fine or _way_open(_help.spots[help_step + 1]):
				_next_help()
			else:   # not quite: the sun has to be exact here
				_help_fine = true
				_help_way -= 1
	elif on_it:
		says = "help_turn"
		help_sun = _one_way(way[_help_way])
		if _sun_off(way[_help_way]) <= (HELP_EXACT if _help_fine else HELP_TURNED):
			_help_way += 1
	else:
		_help_way = 0
		_help_fine = false
		var was := _sun_before(help_step)   # the sun not (or no longer) where this way is dark: turn it back first
		if not _feature.level.auto_sun and _sun_off(was) > (HELP_TURNED if _help_says == "help_turn" else HELP_LOST):
			says = "help_turn"
			help_sun = _one_way(was)
		elif off < HELP_NEAR_M and not him.is_moving() and not _feature.is_move_dragging() and not him.is_hidden():
			_feature.move_to(spot)
	if says != _help_says and _resay <= 0.0:
		_help_says = says
		_say()
		if help_sun != Vector2.INF:
			_loop_finger()
		else:
			_stop_finger()

## Round or up and down, one at a time and the short one first: the way of the sun can run close beside light, a slanting one would
## touch it (the guard stops the sun there).
func _one_way(to: Vector2) -> Vector2:
	var rig := _feature.sun_rig
	var off := Vector2(absf(rig.target_azimuth - to.x), absf(rig.target_elevation - to.y))
	if off.y > HELP_EXACT and off.y < off.x:
		return Vector2(rig.target_azimuth, to.y)
	if off.x > HELP_EXACT and off.x < off.y:
		return Vector2(to.x, rig.target_elevation)
	return to

## Degrees from the sun to where the help wants it. The levels leave slack to the sides only, so up and down counts double.
func _sun_off(to: Vector2) -> float:
	var rig := _feature.sun_rig
	return maxf(absf(rig.target_azimuth - to.x), 2.0 * absf(rig.target_elevation - to.y))

## True when he can walk to `spot` in the shade there is now.
func _way_open(spot: Vector2) -> bool:
	var grid := _feature.level.grid
	var from := grid.nearest_walkable(grid.cell_at(_feature.dracula.global_position))
	var to := grid.nearest_walkable(grid.cell_at(Vector3(spot.x, 0.0, spot.y)))
	return grid.in_bounds(to) and grid.region_from(from)[grid.index_of(to)] != 0

func _next_help() -> void:
	help_step += 1
	_help_way = 0
	_help_fine = false

## Where the sun stands on the way to this spot: at the end of the turn before it.
func _sun_before(step: int) -> Vector2:
	for i in range(step - 1, -1, -1):
		if not _help.suns[i].is_empty():
			return _help.suns[i][-1]
	return Vector2(_feature.level.sun_start_azimuth, _feature.level.sun_start_elevation)

# ── Tips ──────────────────────────────────────────────────────────────────

func _update_tip(delta: float) -> void:
	var over := _tip != ""
	if over:
		if _tip == "gate":
			_show_gate()
		_tip_left -= delta
		if _tip_left > 0.0 and not _tip_done():
			return
		_tip = ""
	for id in _tips if _steps.is_empty() or (_steps[0] != "sun" and _steps[0] != "move") else []:   # basics first
		if _tip_ready(id):
			_tips.erase(id)
			_tip = id
			_tip_left = {"gate": 60.0, "bite": 20.0}.get(id, TIP_TIME)
			_say()
			return
	if over:   # and no next tip
		_begin_step()

## Once, as soon as he sees a gate and its crystal together: the crystal lights up, the gate opens and shuts again.
func _show_gate() -> void:
	for gate: SunGate in _gates if not _gate_shown else []:
		if _feature.run_camera.is_position_in_frustum(gate.global_position) and _feature.run_camera.is_position_in_frustum(gate.crystal.global_position):
			_gate_shown = true
			await get_tree().create_timer(0.7, false).timeout   # first he sees it shut
			gate.demonstrate()
			return

func _tip_ready(id: String) -> bool:
	match id:
		"hop", "run":
			return _find_hop()
		"bite" when _feature.hidden_spot() != null:
			return true   # hidden, waiting for him to pass: the moment to say it
		"fly":
			return _feature.dracula.flight.is_ready and _feature.dracula.flight.spot.is_finite()
		"hide_timer":
			var spot := _feature.hidden_spot()
			return spot != null and spot.max_hide_time > 0.0
	var t := _tip_target(id)
	return t != null and t.global_position.distance_to(_feature.dracula.global_position) <= TIP_RANGE[id]

## A strip of sun close by that he can hop to a shadow he can't walk to. Marks its far side.
## Looks at three cells a frame, all of them in a quarter of a second: in one go it took 4 ms on a PC.
func _find_hop() -> bool:
	var g := _feature.level.grid
	var at := g.cell_at(_feature.dracula.global_position)
	if not g.in_bounds(at) or g.is_busy():
		return false
	var labels := g.walk_labels_near(at)
	var here := labels[g.index_of(at)]
	if here < 0:
		return false
	var side := 2 * HOP_LOOK_CELLS + 1
	for _k in 3:
		_hop_i = (_hop_i + 1) % (side * side)
		@warning_ignore("integer_division")
		var c := at + Vector2i(_hop_i % side, _hop_i / side) - Vector2i(HOP_LOOK_CELLS, HOP_LOOK_CELLS)
		if not g.in_bounds(c) or labels[g.index_of(c)] != here:
			continue
		for n: Array in g._neighbours(c, g.is_walkable):
			if n[2] and labels[g.index_of(n[0])] != here:
				if _hop_spot == null:
					_hop_spot = Marker3D.new()
					_feature.level.add_child(_hop_spot)
				_hop_spot.global_position = g.cell_center(n[0])
				return true
	return false

func _tip_done() -> bool:
	match _tip:
		"guard":
			return _feature.hidden_spot() != null
		"hop", "run":
			return _feature.dracula.has_pending_hop()
		"fly":
			return not _feature.dracula.flight.is_ready
		"hide_timer":
			return _feature.hidden_spot() == null
		"gate":
			return _tip_target("gate") == null
		"bite":
			return _feature.villagers().any(func(v: VillagerController) -> bool: return v.state == VillagerController.State.CHARMED)
	return false

## What a tip points at: the nearest villager, the crystal of the nearest shut gate, the far
## side of a strip to hop; nothing while he hides.
func _tip_target(id: String) -> Node3D:
	if id == "hop" or id == "run":
		return _hop_spot
	if id == "hide_timer" or id == "fly":
		return null
	if id == "gate":
		return _nearest(_gates.filter(func(g: SunGate) -> bool: return not g.is_open)
			.map(func(g: SunGate) -> Node3D: return g.crystal))
	return _nearest(_feature.villagers())

func _nearest(nodes: Array) -> Node3D:
	var best: Node3D = null
	for n: Node3D in nodes:
		if best == null or n.global_position.distance_squared_to(_feature.dracula.global_position) < best.global_position.distance_squared_to(_feature.dracula.global_position):
			best = n
	return best

# ── Pointers ──────────────────────────────────────────────────────────────

func _target() -> Node3D:
	if _tip != "":
		return _tip_target(_tip)
	match current_step():
		"sun":
			return _lesson_spot
		"key":
			return _nearest(_keys.filter(func(k: CryptKey) -> bool: return not k.is_collected))
		"crypt", "goal", "shade", "auto":
			return _feature.level.goal
		"help" when help_step == _help.spots.size() - 1:
			return _feature.level.goal
		"help" when help_sun == Vector2.INF:
			return _help_mark
	return null

## Arrow above the target, or on the screen's edge pointing its way while it is off screen.
## (The camera never yaws: screen right = +x, down = +z.)
func _update_arrow() -> void:
	var t := _nearest(_feature.hide_spots()) if _tip == "guard" else _target()   # not at the guard: where to go
	if t is VillagerController and (t as VillagerController).bite_mark.visible:
		t = null   # the fangs are filling there: don't cover them
	_arrow.modulate.a = 1.0 if t else 0.0
	if t == null:
		return
	var view := _feature.hud.get_play_view_rect()
	view.position += Vector2(ARROW_MARGIN.x, ARROW_MARGIN.y)
	view.size -= Vector2(ARROW_MARGIN.x + ARROW_MARGIN.z, ARROW_MARGIN.y + ARROW_MARGIN.w)
	if t is Marker3D:   # a spot on the ground: the arrow lands on it
		view = view.grow_side(SIDE_TOP, ARROW_MARGIN.y - 260.0)   # still clear of the hint panel
		view = view.grow_side(SIDE_BOTTOM, 200.0)                 # and close to his feet, above the stick
	var above := t.global_position + (Vector3.ZERO if t is Marker3D else Vector3(0.0, 2.6, 0.0))
	if t is VillagerController and (t as VillagerController).meter_label.visible:
		above.y += 1.9   # over his "?" or "!"
	var at := _feature.run_camera.unproject_position(above)
	var down := Vector2.DOWN
	if _feature.run_camera.is_position_behind(above) or not view.has_point(at):
		var to := t.global_position - _feature.dracula.global_position
		down = Vector2(to.x, to.z).normalized()
		var half := view.size * 0.5
		at = view.get_center() + down * minf(half.x / maxf(absf(down.x), 0.001), half.y / maxf(absf(down.y), 0.001))
	at -= down * (sin(_time * 5.0) * 10.0 + 10.0)
	_arrow.rotation = down.angle() - PI * 0.5
	_arrow.position = at - _arrow.pivot_offset

func _stop_finger() -> void:
	if _finger_tween:
		_finger_tween.kill()
	_finger.modulate.a = 0.0

## Ghost finger: fade in, drag along the move, fade out, repeat. Positions are re-read every
## loop, so it follows the camera and the active sun control (stick or strip).
func _loop_finger() -> void:
	_stop_finger()
	var from: Vector2
	var to: Vector2
	if _help:
		if help_sun == Vector2.INF:
			return
		from = _feature.hud.get_joystick().rest_point() if _feature.hud.active_sun_input() is SunJoystick else _feature.hud.active_sun_input().get_global_rect().get_center()
		var way: Vector2 = _feature.hud.active_sun_input().thumb_way(help_sun.x, help_sun.y)
		to = from + way.normalized() * clampf(way.length(), 140.0, 260.0)
	elif current_step() == "sun":
		# Show a push the sun can follow: away from the end of its range it starts nearer to.
		var rig := _feature.sun_rig
		var side := -1.0 if rig.target_azimuth > (rig.azimuth_min + rig.azimuth_max) * 0.5 else 1.0
		var r := _feature.hud.active_sun_input().get_global_rect()
		if _feature.hud.active_sun_input() is SunJoystick:   # the stick's waiting handle; shadows right = sun left
			from = _feature.hud.get_joystick().rest_point()
			to = from - Vector2(150.0 * side, 0.0)
		else:
			from = r.get_center() - Vector2(r.size.x * 0.25 * side, 0.0)
			to = r.get_center() + Vector2(r.size.x * 0.25 * side, -r.size.y * 0.1)
	else:   # "move": where a thumb rests on the side that walks, one full push up (MoveStick.radius)
		var view := _feature.hud.get_play_view_rect()
		from = view.position + view.size * Vector2(0.72 if _feature.hud.get_joystick().left_handed else 0.28, 0.72)
		to = from - Vector2(0.0, 160.0)
	_finger.position = from - FINGER_TIP
	_finger_tween = create_tween()
	_finger_tween.tween_property(_finger, "modulate:a", 0.9, 0.25)
	_finger_tween.tween_property(_finger, "position", to - FINGER_TIP, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_finger_tween.tween_property(_finger, "modulate:a", 0.0, 0.25)
	_finger_tween.tween_interval(0.5)
	_finger_tween.finished.connect(_loop_finger)
