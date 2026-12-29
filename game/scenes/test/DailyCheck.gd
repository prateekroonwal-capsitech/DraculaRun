extends SceneTree
## The attics of the Daily Challenge (headless, a few seconds): every one of the year is as long as its weekday asks for and has no fault
## (DailyBoard.fault()), its shortest way really collects the three drops, no two are alike; over ten years of dates a Monday always gets
## a Monday's attic, the same one whenever it is asked.
##   godot --headless --path . -s res://game/scenes/test/DailyCheck.gd

var _bad := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("DailyCheck: FAIL ", what)

func _initialize() -> void:
	var lines := DailyAttics.LINES
	_check(lines.size() % 7 == 0 and lines.size() >= 364, "%d attics are no whole weeks" % lines.size())
	var seen := {}
	var tricks := {}
	for i in lines.size():
		var b := DailyBoard.read(lines[i])
		_check(lines[i].length() == DailyBoard.W * DailyBoard.H and lines[i].count("B") == 1 and b.drops.size() == DailyBoard.DROPS, "attic %d is not complete" % i)
		_check(b.fault(4 + i % 7) == "", "attic %d: %s" % [i, b.fault(4 + i % 7)])
		_check(not seen.has(lines[i]), "attic %d is the same as %s" % [i, seen.get(lines[i])])
		seen[lines[i]] = i
		var at := b.start
		var got := 0
		var pulled := 0
		for swipe in b.solve():
			var s := b.slide(at, pulled, swipe)
			_check(not s.burnt and not s.way.is_empty(), "attic %d: the shortest way burns him or goes nowhere" % i)
			at = s.way[-1]
			got |= s.got
			pulled = s.pulled
		_check(got == DailyBoard.ALL, "attic %d: a drop is left over" % i)
		tricks.get_or_add("%s%s" % ["web " if b.has(DailyBoard.Cell.WEB) else "", "cord" if b.has(DailyBoard.Cell.CORD) else ""], {})[i % 7] = true
	print("DailyCheck: tricks by weekday (0 = Monday): ", tricks)
	var day := int(Time.get_unix_time_from_datetime_string("2026-12-28") / 86400.0)   # a Monday
	for i in 3653:
		var date := Time.get_date_string_from_unix_time((day + i) * 86400)
		var line := lines.find(_line(DailyBoard.of(date)))
		_check(line % 7 == i % 7, "%s gets the attic of another weekday" % date)
	print("DailyCheck: %s, %d attics, ten years of dates" % ["PASS" if _bad == 0 else "FAIL (%d)" % _bad, lines.size()])
	quit(1 if _bad > 0 else 0)

func _line(b: DailyBoard) -> String:
	var out := ""
	for i in DailyBoard.W * DailyBoard.H:
		var at := (i / DailyBoard.W + 1) * DailyBoard.ROW + i % DailyBoard.W + 1
		out += "B" if at == b.start else "o" if b.drops.has(at) else DailyBoard.SIGNS[b.cells[at]]
	return out
