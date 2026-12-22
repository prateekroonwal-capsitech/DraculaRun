extends SceneTree

## RenderScaler on made-up phones (headless): frame time = fixed + pixels * scale². A fast phone keeps 60 fps
## and gets sharper; a middling one keeps 60 with a softer picture; a slow one settles at a steady 30 with a
## picture it can hold; none of them keeps hopping between two settings.
##   godot --headless --path . -s res://game/scenes/test/RenderScalerCheck.gd

func _initialize() -> void:
	var bad := 0
	for phone: Array in [["fast", 3.0, 12.0, 60], ["middling", 6.0, 38.0, 60], ["Realme 6 Pro", 9.0, 50.0, 30], ["slow", 16.0, 75.0, 30]]:
		RenderScaler.fps_goal = 60
		RenderScaler.level = RenderScaler.START
		RenderScaler.ceiling = RenderScaler.SCALES.size() - 1
		var s := RenderScaler.new()
		var late_changes := 0
		var ms := 0.0
		for n in 400:
			var before := [RenderScaler.fps_goal, RenderScaler.level]
			var scale := RenderScaler.SCALES[RenderScaler.level]
			ms = maxf(phone[1] + phone[2] * scale * scale, 1000.0 / RenderScaler.fps_goal)   # never faster than the cap
			s.decide(ms)
			if n > 200 and before != [RenderScaler.fps_goal, RenderScaler.level]:
				late_changes += 1
		var ok: bool = RenderScaler.fps_goal == phone[3] and (phone[3] == 60 or RenderScaler.level <= RenderScaler.START) and late_changes == 0 and ms <= 1000.0 / RenderScaler.fps_goal * 1.05
		print("  %s: %d fps at scale %.2f, %.1f ms, changes late on %d: %s" % [phone[0], RenderScaler.fps_goal, RenderScaler.SCALES[RenderScaler.level], ms, late_changes, "ok" if ok else "FAILED"])
		bad += 0 if ok else 1
		s.free()
	print("RenderScalerCheck: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	quit(1 if bad else 0)
