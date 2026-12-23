extends SceneTree

## RenderScaler on made-up phones (headless): frame time = fixed + pixels * scale². Each settles behind the loading
## curtain, then plays 400 windows: a fast phone keeps 60 fps and a sharp picture, a middling one 60 with a softer
## picture, a slow one a steady 30 with a picture it can hold. Hiccups change nothing.
##   godot --headless --path . -s res://game/scenes/test/RenderScalerCheck.gd

class MadeUpPhone extends RenderScaler:
	var fixed := 0.0
	var pixels := 0.0
	var _n := 0
	func ms() -> float:   # never faster than the cap
		return maxf(fixed + pixels * SCALES[level] * SCALES[level], 1000.0 / fps_goal)
	func _measure() -> float:
		_n += 1
		return 60.0 if _n % 3 == 1 else ms()   # every third time a hiccup
	func _apply() -> void:
		pass

func _initialize() -> void:
	var bad := 0
	# name, fixed ms, ms per full-size picture, expected: fps and scale behind the curtain, fps and scale in play
	for phone: Array in [["fast", 3.0, 12.0, 60, 0.8, 60, 0.8], ["middling", 6.0, 38.0, 60, 0.52, 60, 0.52],
			["just too slow", 9.0, 50.0, 60, 0.44, 30, 0.6], ["slow", 16.0, 75.0, 30, 0.6, 30, 0.48]]:
		var s := MadeUpPhone.new()
		s.fixed = phone[1]
		s.pixels = phone[2]
		RenderScaler.fps_goal = 60
		RenderScaler._calibrated = false
		await s.calibrate()
		var got := [RenderScaler.fps_goal, RenderScaler.SCALES[RenderScaler.level]]
		var late_changes := 0
		for n in 400:
			var before := [RenderScaler.fps_goal, RenderScaler.level]
			s.decide(s.ms())
			if n > 200 and before != [RenderScaler.fps_goal, RenderScaler.level]:
				late_changes += 1
		got.append_array([RenderScaler.fps_goal, RenderScaler.SCALES[RenderScaler.level]])
		var ok: bool = got == phone.slice(3) and late_changes == 0 and s.ms() <= 1000.0 / RenderScaler.fps_goal * 1.05
		print("  %s: %d fps at scale %.2f, in play %d at %.2f: %s" % ([phone[0]] + got + ["ok" if ok else "FAILED"]))
		bad += 0 if ok else 1
		s.free()
	# The Realme 6 Pro on 2026-12-23: 60 fps at the smallest scale, now and then 1.5 s with late frames, once a stutter.
	RenderScaler.fps_goal = 60
	RenderScaler.level = 0
	var hiccups := RenderScaler.new()
	hiccups.decide(60.0)
	for n in 200:
		hiccups.decide(18.7 if n % 12 < 2 else 1000.0 / 60.0)
	print("  60 fps with hiccups: %d fps: %s" % [RenderScaler.fps_goal, "ok" if RenderScaler.fps_goal == 60 else "FAILED"])
	bad += 0 if RenderScaler.fps_goal == 60 else 1
	hiccups.free()
	print("RenderScalerCheck: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	quit(1 if bad else 0)
