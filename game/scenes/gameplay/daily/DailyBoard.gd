class_name DailyBoard
extends RefCounted

## The attic of one day, seen from above, a slide puzzle: the bat flies until a crate or a cobweb stops him. Sunlight through an open
## shutter sends him back; the cord on his way closes the open shutters and opens the closed ones. Plain data, DailyPanel draws it.
## A year of them (DailyAttics) comes from tools/make_attics.gd: the same for everybody, no internet, nothing to work out on a phone.

const W := 7
const H := 9
const ROW := W + 2          # one ring of crates round the floor
const CELLS := ROW * (H + 2)
const DROPS := 3
const ALL := (1 << DROPS) - 1
const STATES := CELLS * (ALL + 1) * 2   # where he is + the drops he has (bits) * CELLS + the cord pulled or not * (ALL + 1) * CELLS
const SWIPES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const STEPS: Array[int] = [-ROW, 1, ROW, -1]   # the same, as steps from cell to cell
enum Cell { FLOOR, CRATE, WEB, CORD, SUN, SHUT }   # SHUT: a closed shutter, and SUN once the cord is pulled; the other way round, too
const SIGNS := ".#w?*="   # in DailyAttics, in the order of Cell; B = the bat, o = a drop

var cells := PackedByteArray()
var drops := PackedInt32Array()
var start: int = 0
var _after := PackedInt32Array()   # [(pulled * CELLS + at) * 4 + swipe]: where that ends, packed; see next()

## A line for each day, Mondays first; 52 weeks, then from the beginning.
static func of(date: String) -> DailyBoard:
	var day := int(Time.get_unix_time_from_datetime_string(date) / 86400.0) - 4   # 1970-01-05 was a Monday
	return read(DailyAttics.LINES[posmod(day, DailyAttics.LINES.size())])

static func read(line: String) -> DailyBoard:
	var b := DailyBoard.new()
	b.cells.resize(CELLS)
	b.cells.fill(Cell.CRATE)
	for i in line.length():
		var at := (i / W + 1) * ROW + i % W + 1
		b.cells[at] = maxi(SIGNS.find(line[i]), Cell.FLOOR)
		if line[i] == "B":
			b.start = at
		elif line[i] == "o":
			b.drops.append(at)
	return b

static func cell(at: int) -> Vector2i:
	return Vector2i(at % ROW - 1, at / ROW - 1)

func has(kind: Cell) -> bool:
	return cells.has(kind)

## One swipe from `at` with the cord `pulled` (0 or 1): {way: the cells he flies over, got: the drops on it (bits), pulled: the cord
## after it, burnt: the last cell lies in the sun, so he is back at `at` and nothing has changed}.
func slide(at: int, pulled: int, swipe: int) -> Dictionary:
	var way := PackedInt32Array()
	var got := 0
	var now := pulled
	var to := at + STEPS[swipe]
	while cells[to] != Cell.CRATE:
		way.append(to)
		if cells[to] == Cell.SUN + now:
			return {"way": way, "got": 0, "pulled": pulled, "burnt": true}
		var drop := drops.find(to)
		if drop >= 0:
			got |= 1 << drop
		if cells[to] == Cell.WEB:
			break
		if cells[to] == Cell.CORD:
			now = 1 - now
		to += STEPS[swipe]
	return {"way": way, "got": got, "pulled": now, "burnt": false}

## The shortest way to every drop he has not `got` yet: swipes, empty = there is none.
func solve(at: int = start, got: int = 0, pulled: int = 0) -> PackedInt32Array:
	var from := reach((pulled * (ALL + 1) + got) * CELLS + at, true)
	var out := PackedInt32Array()
	for state in STATES:
		if from[state] == -1 or state / CELLS % (ALL + 1) != ALL:
			continue
		while from[state] >= 0:
			out.append(from[state] % 4)
			state = from[state] / 4
		out.reverse()
		break
	return out

## The state after a swipe, -1: he stays where he is, by a crate or by the sun.
func next(state: int, swipe: int) -> int:
	if _after.is_empty():
		_after.resize(CELLS * 2 * 4)
		_after.fill(-2)
	var pulled := state / ((ALL + 1) * CELLS)
	var key := (pulled * CELLS + state % CELLS) * 4 + swipe
	if _after[key] == -2:
		var s := slide(state % CELLS, pulled, swipe)
		_after[key] = -1 if s.burnt or s.way.is_empty() else (s.pulled * (ALL + 1) + s.got) * CELLS + s.way[-1]
	var to := _after[key]
	return to if to == -1 else to + (state / CELLS % (ALL + 1) & ~(to / CELLS)) * CELLS

## Every state he can get to -> the state before * 4 + swipe; -1 never, -2 the first one.
func reach(first: int, stop_at_all: bool) -> PackedInt32Array:
	var from := PackedInt32Array()
	from.resize(STATES)
	from.fill(-1)
	from[first] = -2
	var queue := PackedInt32Array([first])
	var k := 0
	while k < queue.size():
		var state := queue[k]
		k += 1
		for swipe in 4:
			var to := next(state, swipe)
			if to == -1 or from[to] != -1:
				continue
			from[to] = state * 4 + swipe
			if stop_at_all and to / CELLS % (ALL + 1) == ALL:
				return from
			queue.append(to)
	return from

## What is wrong with it as a puzzle for a day that wants `swipes`, "" = nothing: each trick in it is needed, the sun is in his way, he
## can go wrong on every second swipe of the shortest way at least, and wherever he gets to the drops can still be won.
func fault(swipes: int) -> String:
	var way := solve()
	if way.size() != swipes:
		return "%d swipes, not %d" % [way.size(), swipes]
	for trick: Cell in [Cell.WEB, Cell.CORD]:
		if has(trick):
			var plain := DailyBoard.new()
			plain.drops = drops
			plain.start = start
			for c in cells:
				plain.cells.append(Cell.FLOOR if c == trick else c)
			if not plain.solve().is_empty():
				return "it can be solved without the %s" % ["", "", "cobwebs", "cord"][trick]
	var choices := 0
	var state := start
	for swipe in way:
		choices += int(ends(state).size() > 1)
		state = next(state, swipe)
	if choices * 2 < way.size():
		return "only %d swipes with a choice" % choices
	var from := reach(start, false)
	var states: Array[int] = []
	var burns := 0
	for s in STATES:
		if from[s] != -1:
			states.append(s)
			for swipe in 4:
				burns += int(slide(s % CELLS, s / ((ALL + 1) * CELLS), swipe).burnt)
	if burns < 3:
		return "the sun is hardly in his way"
	var alive := {}   # states the drops can be won from
	var more := true
	while more:
		more = false
		for s in states:
			if alive.has(s):
				continue
			if s / CELLS % (ALL + 1) == ALL or alive.has(next(s, 0)) or alive.has(next(s, 1)) or alive.has(next(s, 2)) or alive.has(next(s, 3)):
				alive[s] = true
				more = true
	return "" if alive.size() == states.size() else "he can get stuck"

## The different states one swipe can bring him to.
func ends(state: int) -> Dictionary:
	var out := {}
	for swipe in 4:
		out[next(state, swipe)] = true
	out.erase(-1)
	return out
