extends Node

## Camera check for every level, through the real game. Deterministic with --fixed-fps 60.
## Per level it records (1) the level intro and (2) a scripted walk along the level's route
## (a stand-in target the camera follows: walk 2.5 s, stop 0.7 s, like drags) and prints:
##   path m / s, peak speed (m/s and screen widths/s), peak acceleration and jerk, peak pitch rate,
##   the jolt where the intro hands over to the follow camera, frames with the camera inside a
##   building, its lowest clearance above a roof, frames where a building hides the view
##   (intro: camera → view centre; walk: camera → walker) and frames with the walker outside
##   the safe box. Then (3) the crypt door at the end: the very picture the level began with.
##   godot --headless --fixed-fps 60 --path . res://game/scenes/test/CameraCheck.tscn [-- --levels=1,3]
## Test harness only: it may use ServiceRegistry.

const WALK_SPEED := 5.0      # DraculaController.walk_speed
const WALK_TIME := 2.5
const STOP_TIME := 0.7

var _boxes: Array[AABB] = []
var _bad := 0
var _door_pos := Vector3.ZERO   # the level's first picture: where the camera stands, and its tilt
var _door_tilt := 0.0

func _ready() -> void:
	if not has_meta("is_driver"):
		var driver := Node.new()
		driver.name = "CameraCheckDriver"
		driver.set_meta("is_driver", true)
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	var registry := get_tree().root.get_node_or_null("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child(services)
	var scene := registry.get_service(&"scene") as SceneManager
	var catalog: LevelCatalog = load("res://game/scenes/gameplay/shadow_run/level/level_catalog.tres")
	var only: Array[int] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			for n in a.substr(9).split(","):
				only.append(int(n))
	var prev := 0
	for i in catalog.get_level_count():
		if not only.is_empty() and not only.has(i + 1):
			continue
		while scene.is_loading():   # with --fixed-fps a walk ends before the launch screen is down; go_to is refused until then
			await get_tree().process_frame
		scene.go_to(catalog.get_entry(i).scene_path)
		var f := await _wait_feature(prev)
		if f == null:
			print("L%d did not start" % (i + 1))
			_bad += 1
			continue
		prev = f.get_instance_id()
		for v in f.villagers():
			v.set_active(false)
		f.sensor.set_active(false)
		_collect_boxes(f.level)
		await _record_intro(i + 1, f)
		await _record_walk(i + 1, f)
	print("CameraCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

## Every visible mesh taller than 1.5 m (houses, walls, towers, trees) as a world AABB.
func _collect_boxes(level: Node) -> void:
	_boxes.clear()
	var props := level.get_node_or_null("Props")
	if props == null:
		return
	for n in props.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or n is Sprite3D or n is GPUParticles3D or n is CPUParticles3D:
			continue
		var box := gi.global_transform * gi.get_aabb()
		if box.size.y > 1.5:
			_boxes.append(box)

class Track:
	var label := ""
	var pos: Array[Vector3] = []
	var pitch: Array[float] = []
	var width: Array[float] = []   # ground width seen across the screen centre (m)
	var inside := 0
	var hidden := 0
	var off_box := 0
	var clamps := 0
	var unfaded := 0   # walk: a house hides him and none of the houses in the way is faded
	var clearance := INF

func _sample(t: Track, cam: Camera3D, look_at: Vector3) -> void:
	var p := cam.global_position
	t.pos.append(p)
	t.pitch.append(rad_to_deg(-cam.global_rotation.x))
	var dir := -cam.global_basis.z
	var along := p.y / maxf(-dir.y, 0.05)
	t.width.append(2.0 * tan(deg_to_rad(cam.fov) * 0.5) * along)
	for b in _boxes:
		if b.grow(0.3).has_point(p):
			t.inside += 1
			break
	for b in _boxes:
		if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
			t.clearance = minf(t.clearance, p.y - b.end.y)
	var to := look_at
	if to == Vector3.INF:   # the view centre on the ground
		to = p + dir * along
	var seg_end := to - (to - p).normalized() * 0.6
	for b in _boxes:
		if b.intersects_segment(p, seg_end):
			t.hidden += 1
			break

func _report(t: Track, dt: float, extra := "") -> void:
	var n := t.pos.size()
	if n < 4:
		print("  %s: only %d frames" % [t.label, n])
		_bad += 1
		return
	var length := 0.0
	var vmax := 0.0
	var swmax := 0.0
	var amax := 0.0
	var jmax := 0.0
	var prmax := 0.0
	var prev_v := Vector3.ZERO
	var prev_a := Vector3.ZERO
	var spikes: PackedStringArray = []
	for i in range(1, n):
		var v := (t.pos[i] - t.pos[i - 1]) / dt
		length += (t.pos[i] - t.pos[i - 1]).length()
		vmax = maxf(vmax, v.length())
		swmax = maxf(swmax, Vector2(v.x, v.z).length() / maxf(t.width[i], 0.1))
		prmax = maxf(prmax, absf(t.pitch[i] - t.pitch[i - 1]) / dt)
		if i >= 2:
			var a := (v - prev_v) / dt
			if a.length() > 150.0 and spikes.size() < 4:
				spikes.append("f%d %.2fs a=%.0f p=%s" % [i, i * dt, a.length(), str(t.pos[i])])
			amax = maxf(amax, a.length())
			if i >= 3:
				jmax = maxf(jmax, ((a - prev_a) / dt).length())
			prev_a = a
		prev_v = v
	print("  %s: %.1f m in %.2f s | peak %.1f m/s = %.2f screens/s | accel %.1f m/s² | jerk %.0f m/s³ | pitch %.0f°/s | inside %d | lowest roof clearance %s | view hidden %d/%d frames%s%s" % [
		t.label, length, n * dt, vmax, swmax, amax, jmax, prmax, t.inside,
		"%.1f m" % t.clearance if t.clearance != INF else "-", t.hidden, n,
		" | walker off safe box %d, hard clamps %d, hidden and not faded %d" % [t.off_box, t.clamps, t.unfaded] if t.label.contains("walk") else "", extra])
	if not spikes.is_empty():
		print("    spikes: " + " | ".join(spikes))
	if t.inside > 0:
		_bad += 1

func _record_intro(num: int, f: ShadowRunFeature) -> void:
	var cam := f.run_camera
	var t := Track.new()
	t.label = "L%d intro" % num
	var dt := 1.0 / 60.0
	var guard := 0
	var past := 0        # frames whose view reaches more than 1 m past the level's edge
	var past_max := 0.0
	while cam.is_intro_playing() and guard < 60 * 20:
		if f.is_story_card_open():   # level 11: the flight waits behind it
			f.close_story_card()
		_sample(t, cam, Vector3.INF)
		var over := _past_edge(cam)
		past_max = maxf(past_max, over)
		if over > 1.0:
			past += 1
		await get_tree().process_frame
		guard += 1
	_door_pos = t.pos[0]
	_door_tilt = t.pitch[0]
	# Hand-over: the first follow frames must continue the motion (no jolt).
	var last_v := (t.pos[-1] - t.pos[-2]) / dt if t.pos.size() >= 2 else Vector3.ZERO
	var p0 := cam.global_position
	await get_tree().process_frame
	var v_after := (cam.global_position - p0) / dt
	var jolt := (v_after - last_v).length()
	_report(t, dt, " | hand-over jolt %.2f m/s | view past level edge %d frames (max %.1f m)" % [jolt, past, past_max])
	if jolt > 1.0:
		_bad += 1
	# Target, one smooth rise, one smooth glide to Dracula: height and tilt may each swell twice (up,
	# down) and no more. A third swell is a flight that goes up or comes down in stages.
	var heights: Array[float] = []
	for p in t.pos:
		heights.append(p.y)
	var h := _swells(heights)
	var a := _swells(t.pitch)
	if h > 2 or a > 2:
		print("    FAIL: the flight moves in stages (height %d swells, tilt %d, want 2)" % [h, a])
		_bad += 1

## How often the speed of a value swells and dies down again (ripples under 6 % of its peak ignored).
func _swells(v: Array[float]) -> int:
	var speed: Array[float] = []
	var top := 0.0001
	for i in v.size() - 1:
		var acc := 0.0
		var n := 0
		for j in range(maxi(0, i - 5), mini(v.size() - 1, i + 6)):
			acc += v[j + 1] - v[j]
			n += 1
		speed.append(absf(acc / n))
		top = maxf(top, speed[-1])
	var count := 0
	var rising := false
	var ref := 0.0
	for x in speed:
		if (not rising and x > ref + 0.06 * top) or (rising and x < ref - 0.06 * top):
			rising = not rising
			ref = x
			if rising:
				count += 1
		elif (rising and x > ref) or (not rising and x < ref):
			ref = x
	return count

func _record_walk(num: int, f: ShadowRunFeature) -> void:
	var cam := f.run_camera
	var route: PackedVector3Array = f.level.camera_rail
	if route.size() < 2:
		return
	var walker := Node3D.new()
	walker.name = "CameraCheckWalker"
	f.level.add_child(walker)
	walker.global_position = route[0]
	cam.follow(walker)
	f.sensor.set_active(false)   # the end of the intro woke it: level 16's light would burn him where he stands
	var t := Track.new()
	t.label = "L%d walk " % num
	var dt := 1.0 / 60.0
	var seg := 0
	var clock := 0.0
	var play_rect: Rect2 = cam.get_play_view_rect()
	var safe := play_rect.grow_individual(-play_rect.size.x * cam.safe_box_margin_h, -play_rect.size.y * cam.safe_box_margin_v,
		-play_rect.size.x * cam.safe_box_margin_h, -play_rect.size.y * cam.safe_box_margin_v).grow(2.0)
	while seg < route.size() - 1:
		clock += dt
		var walking := fmod(clock, WALK_TIME + STOP_TIME) < WALK_TIME
		if walking:
			var step := WALK_SPEED * dt
			while step > 0.0 and seg < route.size() - 1:
				var to := route[seg + 1]
				var d := walker.global_position.distance_to(to)
				if d <= step:
					walker.global_position = to
					step -= d
					seg += 1
				else:
					walker.global_position += (to - walker.global_position) / d * step
					step = 0.0
		await get_tree().process_frame
		_sample(t, cam, walker.global_position + Vector3(0.0, 0.8, 0.0))
		if not safe.has_point(cam.unproject_position(walker.global_position)):
			t.off_box += 1
		if cam.debug_hard_clamp:
			t.clamps += 1
		if not _faded_or_clear(cam, walker.global_position + Vector3(0.0, 0.8, 0.0)):
			t.unfaded += 1
	for k in 90:   # settle at the goal
		await get_tree().process_frame
		_sample(t, cam, walker.global_position + Vector3(0.0, 0.8, 0.0))
	_report(t, dt)
	await _check_door(num, f)
	cam.follow(f.dracula)
	walker.queue_free()

## He is at the door and the camera comes down to it.
func _check_door(num: int, f: ShadowRunFeature) -> void:
	var t := Track.new()
	t.label = "L%d door " % num
	f.run_camera.look_at_door(f.level.goal.door_position() + Vector3.UP * 1.3, 0.9)
	for k in 70:
		await get_tree().process_frame
		_sample(t, f.run_camera, Vector3.INF)
	_report(t, 1.0 / 60.0)
	if t.pos[-1].distance_to(_door_pos) > 0.05 or absf(t.pitch[-1] - _door_tilt) > 0.5:
		print("    FAIL: not the level's first picture of the door (%.1f m off, tilt %.1f°, was %.1f°)" % [t.pos[-1].distance_to(_door_pos), t.pitch[-1], _door_tilt])
		_bad += 1
	f.run_camera._door_weight = 0.0   # with reduced motion: the same picture, at once
	UiMotion.reduced = true
	f.run_camera.look_at_door(f.level.goal.door_position() + Vector3.UP * 1.3, 0.9)
	for k in 3:
		await get_tree().process_frame
	UiMotion.reduced = false
	if f.run_camera.global_position.distance_to(_door_pos) > 0.05:
		print("    FAIL: with reduced motion the door is not shown (%.1f m off)" % f.run_camera.global_position.distance_to(_door_pos))
		_bad += 1

## How far (m) the play view's ground reaches past the level's bounds: rays through its 4 corners.
func _past_edge(cam: RunCameraController) -> float:
	var b: Rect2 = cam.level_bounds
	var play: Rect2 = cam.get_play_view_rect()
	var worst := 0.0
	for k in 4:
		var sp := Vector2(play.position.x if k % 2 == 0 else play.end.x, play.position.y if k < 2 else play.end.y)
		var o := cam.project_ray_origin(sp)
		var d := cam.project_ray_normal(sp)
		if d.y >= -0.001:
			return INF
		var hit := o + d * (o.y / -d.y)
		worst = maxf(worst, maxf(maxf(b.position.x - hit.x, hit.x - b.end.x), maxf(b.position.y - hit.z, hit.z - b.end.y)))
	return worst

## True when nothing hides the walker's chest, or a house in the way is at least half faded.
func _faded_or_clear(cam: RunCameraController, chest: Vector3) -> bool:
	var p := cam.global_position
	var end := chest - (chest - p).normalized() * 0.6
	var hidden := false
	for i in cam._occluders.size():
		if cam._occluder_boxes[i].intersects_segment(p, end):
			hidden = true
			if (cam._occluder_fade[i] if cam._occluder_shaded[i] else cam._occluders[i].transparency) >= 0.5 * cam.occluded_transparency:
				return true
	return not hidden

func _wait_feature(previous_id: int) -> ShadowRunFeature:
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs is ShadowLevel:
			var f := cs.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature
			if f and f.get_instance_id() != previous_id and (f.is_running() or (f.run_camera and f.run_camera.is_intro_playing())):
				return f
	return null
