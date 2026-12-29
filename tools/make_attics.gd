extends SceneTree
## Makes a year of attics for the Daily Challenge into game/scenes/gameplay/daily/DailyAttics.gd (rules: DailyBoard).
## For each day it changes a random attic step by step until it is as long as the weekday asks for and has no fault (DailyBoard.fault()),
## does that TRIES times and keeps the most interesting one. Seeded: same script, same attics. All at once takes minutes, so in parts:
##   godot --headless --path . -s res://tools/make_attics.gd -- <part> <parts> <folder>      each part writes <folder>/<part>.txt
##   godot --headless --path . -s res://tools/make_attics.gd -- join <parts> <folder>        puts them together

const B := preload("res://game/scenes/gameplay/daily/DailyBoard.gd")
const OUT := "res://game/scenes/gameplay/daily/DailyAttics.gd"
const DAYS := 364
const TRIES := 6
## Monday to Sunday: swipes of the shortest way, and how many of each thing. One trick a day, both at the weekend.
const WEEK: Array[Dictionary] = [
	{"swipes": 4, B.Cell.CRATE: 12, B.Cell.SUN: 6, B.Cell.SHUT: 0, B.Cell.WEB: 0, B.Cell.CORD: 0},
	{"swipes": 5, B.Cell.CRATE: 10, B.Cell.SUN: 6, B.Cell.SHUT: 0, B.Cell.WEB: 3, B.Cell.CORD: 0},
	{"swipes": 6, B.Cell.CRATE: 11, B.Cell.SUN: 5, B.Cell.SHUT: 4, B.Cell.WEB: 0, B.Cell.CORD: 1},
	{"swipes": 7, B.Cell.CRATE: 10, B.Cell.SUN: 6, B.Cell.SHUT: 0, B.Cell.WEB: 3, B.Cell.CORD: 0},
	{"swipes": 8, B.Cell.CRATE: 11, B.Cell.SUN: 5, B.Cell.SHUT: 4, B.Cell.WEB: 0, B.Cell.CORD: 1},
	{"swipes": 9, B.Cell.CRATE: 10, B.Cell.SUN: 5, B.Cell.SHUT: 4, B.Cell.WEB: 2, B.Cell.CORD: 1},
	{"swipes": 10, B.Cell.CRATE: 10, B.Cell.SUN: 5, B.Cell.SHUT: 4, B.Cell.WEB: 2, B.Cell.CORD: 1},
]
const PLACES := B.W * B.H
var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var parts := int(args[1])
	if args[0] == "join":
		return _join(parts, args[2])
	var lines: Array[String] = []
	for day in range(int(args[0]), DAYS, parts):
		_rng.seed = 7000 + day
		var best := ""
		var top := -INF
		for k in TRIES:
			var line := _make(WEEK[day % 7])
			var points := _interest(line)
			if points > top:
				top = points
				best = line
		lines.append(best)
	FileAccess.open(args[2].path_join(args[0] + ".txt"), FileAccess.WRITE).store_string("\n".join(lines))
	quit()

func _join(parts: int, folder: String) -> void:
	var by_part: Array[PackedStringArray] = []
	for p in parts:
		by_part.append(FileAccess.get_file_as_string(folder.path_join("%d.txt" % p)).split("\n"))
	var text := "class_name DailyAttics\n\n## The attics of the Daily Challenge, a line a day: 7 signs a row, 9 rows (DailyBoard.SIGNS).\n## Made by tools/make_attics.gd, not by hand.\n\nconst LINES: Array[String] = [\n"
	for day in DAYS:
		text += "\t\"%s\",\n" % by_part[day % parts][day / parts]
	FileAccess.open(OUT, FileAccess.WRITE).store_string(text + "]\n")
	print("%d attics" % DAYS)
	quit()

func _make(plan: Dictionary) -> String:
	while true:
		var line := _random(plan)
		var n := B.read(line).solve().size()
		for k in 200:
			if n == plan.swipes and B.read(line).fault(plan.swipes) == "":
				return line
			var other := _changed(line)
			var m := B.read(other).solve().size()
			if n == 0 or m > 0 and absi(plan.swipes - m) <= absi(plan.swipes - n):
				line = other
				n = m
	return ""

## Few shortest ways, many wrong ones, the cord pulled and the cobwebs used more than once, sun beside his way.
func _interest(line: String) -> float:
	var b := B.read(line)
	var state := b.start
	var points := 0.0
	var pulls := 0
	var webs := 0
	for swipe in b.solve():
		points += b.ends(state).size() * 0.5
		var pulled := state / ((B.ALL + 1) * B.CELLS)
		for other in 4:
			points += 0.5 * int(b.slide(state % B.CELLS, pulled, other).burnt)
		var way: PackedInt32Array = b.slide(state % B.CELLS, pulled, swipe).way
		pulls += Array(way).filter(func(at: int) -> bool: return b.cells[at] == B.Cell.CORD).size()
		webs += int(b.cells[way[-1]] == B.Cell.WEB)
		state = b.next(state, swipe)
	points += 3.0 * mini(pulls, 3) + 2.0 * mini(webs, 3)
	points += 2.0 * log(b.reach(b.start, false).count(-1) * -1.0 + B.STATES) / log(2.0)
	return points - 1.5 * mini(_ways(b), 6)

## How many shortest ways there are.
func _ways(b: DailyBoard) -> int:
	var now := {b.start: 1}
	for k in b.solve().size():
		var then := {}
		for state: int in now:
			for swipe in 4:
				var to := b.next(state, swipe)
				if to != -1:
					then[to] = then.get(to, 0) + now[state]
		now = then
	var n := 0
	for state: int in now:
		if state / B.CELLS % (B.ALL + 1) == B.ALL:
			n += now[state]
	return n

func _random(plan: Dictionary) -> String:
	var line := "B" + "o".repeat(B.DROPS)
	for kind: B.Cell in [B.Cell.CRATE, B.Cell.SUN, B.Cell.SHUT, B.Cell.WEB, B.Cell.CORD]:
		line += B.SIGNS[kind].repeat(plan[kind])
	var signs := Array(line.rpad(PLACES, ".").split(""))
	for i in range(PLACES - 1, 0, -1):
		var k := _rng.randi() % (i + 1)
		var kept: String = signs[i]
		signs[i] = signs[k]
		signs[k] = kept
	return "".join(signs)

## The same attic with one thing on it moved to a free place.
func _changed(line: String) -> String:
	var from := _rng.randi() % PLACES
	while line[from] == ".":
		from = _rng.randi() % PLACES
	if _rng.randi() % 6 == 0:   # the bat has no more chances than a crate otherwise
		from = line.find("B")
	var to := _rng.randi() % PLACES
	while line[to] != ".":
		to = _rng.randi() % PLACES
	var out := line
	out[to] = line[from]
	out[from] = "."
	return out
