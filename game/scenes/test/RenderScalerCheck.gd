extends SceneTree

## RenderScaler on made-up phones (headless). Each settles behind the loading curtain, then plays 400 windows: a fast
## phone keeps the sharp picture, a slower one gets a softer picture. Hiccups change nothing, and neither do frames
## that the phone holds back (its screen, a battery saver) while the graphics chip has little to do.
##   godot --headless --path . -s res://game/scenes/test/RenderScalerCheck.gd

class MadeUpPhone extends RenderScaler:
	var fixed := 0.0        # ms on the graphics chip whatever the size
	var pixels := 0.0       # the same for a full-size picture
	var frame := 0.0        # ms a frame lasts at least on this phone
	var measured := true    # false: the graphics chip can't be timed
	var _n := 0
	func ms() -> float:
		var gpu := fixed + pixels * SCALES[level] * SCALES[level]
		return picture_ms(maxf(gpu, frame), gpu if measured else 0.0)
	func _measure() -> float:
		_n += 1
		return 60.0 if _n % 3 == 1 else ms()   # every third time a hiccup
	func _apply() -> void:
		pass

func _initialize() -> void:
	var bad := 0
	# name, ms on the graphics chip: fixed and per full-size picture, ms a frame lasts at least, chip can be timed,
	# expected scale behind the curtain and in play
	for phone: Array in [["fast, 60 Hz", 3.0, 12.0, 16.7, true, 0.6, 0.6], ["fast, 120 Hz", 3.0, 12.0, 8.3, true, 0.6, 0.6],
			["middling", 6.0, 38.0, 16.7, true, 0.52, 0.52], ["middling, not timed", 6.0, 38.0, 16.7, false, 0.52, 0.52],
			["slow", 16.0, 75.0, 16.7, true, 0.44, 0.44],
			["fast, held at 45 fps", 3.0, 12.0, 22.2, true, 0.6, 0.6], ["fast, held at 30 fps", 3.0, 12.0, 33.3, true, 0.6, 0.6],
			["fast, held at 20 fps", 3.0, 12.0, 50.0, true, 0.6, 0.6], ["fast, held at 15 fps", 3.0, 12.0, 66.7, true, 0.6, 0.6]]:
		var s := MadeUpPhone.new()
		s.fixed = phone[1]
		s.pixels = phone[2]
		s.frame = phone[3]
		s.measured = phone[4]
		RenderScaler._calibrated = false
		await s.calibrate()
		var got := [RenderScaler.SCALES[RenderScaler.level]]
		for n in 400:
			s.decide(s.ms())
		got.append(RenderScaler.SCALES[RenderScaler.level])
		var ok: bool = got == phone.slice(5)
		print("  %s: scale %.2f, in play %.2f: %s" % ([phone[0]] + got + ["ok" if ok else "FAILED"]))
		bad += 0 if ok else 1
		s.free()
	# The Realme 6 Pro on 2026-12-23: 60 fps, now and then 1.5 s with late frames, once a stutter.
	RenderScaler.level = 1
	var hiccups := RenderScaler.new()
	hiccups.decide(60.0)
	for n in 200:
		hiccups.decide(18.7 if n % 12 < 2 else 1000.0 / 60.0)
	print("  60 fps with hiccups: %s" % ("ok" if RenderScaler.level == 1 else "FAILED"))
	bad += 0 if RenderScaler.level == 1 else 1
	hiccups.free()
	print("RenderScalerCheck: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	quit(1 if bad else 0)
