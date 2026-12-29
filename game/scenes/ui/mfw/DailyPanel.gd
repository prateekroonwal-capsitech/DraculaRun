class_name DailyPanel
extends UIController

## The Daily Challenge, a full-screen sheet over the map: a swipe sends the bat flying until something stops him, sunlight sends him
## back to where the swipe began. All three drops of blood and it is solved: they go to his capes (DailyChallenge).
## DailyBoard has the rules and the attic. The opener calls setup() right after pushing it.

const NAME := "Daily Challenge"
const HOW := "Swipe the bat to all 3 drops. He can't stop himself!"   # the whole puzzle in one line; cobweb, cord and sun show themselves what they do
const CELL := 120.0   # px on floor.png, as CELL and wall in tools/paint_ui/attic.py
const WALL := 30.0
const SWIPE_LENGTH := 48.0   # px the finger moves
const CELL_TIME := 0.055     # s per cell
const BURNT := Color(1.0, 0.42, 0.2)
const NOT_YET := Color(0.32, 0.26, 0.42, 0.85)
const SUNBEAM := preload("res://game/assets/sprites/single/ui/daily/sunbeam.png")
const SHUTTER := preload("res://game/assets/sprites/single/ui/daily/shutter.png")
const PICTURES: Dictionary = {   # DailyBoard.Cell -> picture
	DailyBoard.Cell.CRATE: preload("res://game/assets/sprites/single/ui/daily/crate.png"), DailyBoard.Cell.WEB: preload("res://game/assets/sprites/single/ui/daily/web.png"),
	DailyBoard.Cell.CORD: preload("res://game/assets/sprites/single/ui/daily/cord.png"), DailyBoard.Cell.SUN: SUNBEAM, DailyBoard.Cell.SHUT: SHUTTER}
const DROP := preload("res://game/assets/sprites/single/ui/story/blood_drop.png")
const WINGS := preload("res://game/assets/audio/sfx/wings.wav")
const TAKE := preload("res://game/assets/audio/sfx/drop.wav")
const BURN := preload("res://game/assets/audio/sfx/tss.wav")
const BUMP := preload("res://game/assets/audio/sfx/knock.wav")
const CLATTER := preload("res://game/assets/audio/sfx/shutter.wav")
const STUCK := preload("res://game/assets/audio/sfx/rustle.wav")
const WIN := preload("res://game/assets/audio/sfx/win_tune.wav")

@onready var _place: Control = %Place
@onready var _attic: TextureRect = %Attic
@onready var _bat: Sprite2D = %Bat
@onready var _glove: Sprite2D = %Glove
@onready var _hint: Label = %Hint
@onready var _icons: Array[Node] = %Got.get_children()

var _save: SaveManager
var _date: String
var _board: DailyBoard
var _drops: Array[Sprite2D] = []
var _windows: Dictionary = {}   # cell -> its picture: open shutters and closed ones
var _cord: Sprite2D
var _swinging: bool = false
var _at: int = 0
var _got: int = 0            # drops he has, a bit each
var _pulled: int = 0         # the cord
var _swipes: int = 0
var _flight: Tween
var _first: int = 0          # the first swipe of the shortest way, for the glove
var _next: int = -1          # a swipe made while he was still flying
var _finger := Vector2.INF   # where the finger went down
var _time: float = 0.0

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the map is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $SafeArea)
	UiMotion.add_press_feedback(self)
	$Dim.gui_input.connect(_on_touch)
	_place.resized.connect(_fit)
	%AgainButton.pressed.connect(_start)
	%CloseButton.pressed.connect(close)

func setup(save: SaveManager, date: String = DailyChallenge.today()) -> void:
	_save = save
	_date = date   # stays, over midnight too
	_board = DailyBoard.of(date)
	_first = _board.solve()[0]
	for y in DailyBoard.H:
		for x in DailyBoard.W:
			var at := (y + 1) * DailyBoard.ROW + x + 1
			var kind := _board.cells[at]
			if kind == DailyBoard.Cell.FLOOR:
				continue
			var thing := _put(PICTURES[kind], at)
			if kind == DailyBoard.Cell.CORD:
				_cord = thing
			elif kind in [DailyBoard.Cell.SUN, DailyBoard.Cell.SHUT]:
				_windows[at] = thing
	for at in _board.drops:
		_drops.append(_put(DROP, at))
		_drops[-1].scale = Vector2.ONE * 84.0 / DROP.get_height()
	_glove.visible = DailyChallenge.drops(save) == 0   # until he has solved one
	_fit()
	_start()
	set_process(true)

func _put(picture: Texture2D, at: int) -> Sprite2D:
	var thing := Sprite2D.new()
	thing.texture = picture
	thing.position = _spot(at)
	%Things.add_child(thing)
	return thing

func _spot(at: int) -> Vector2:
	return Vector2.ONE * WALL + (Vector2(DailyBoard.cell(at)) + Vector2.ONE * 0.5) * CELL

func _fit() -> void:
	var picture := _attic.texture.get_size()
	var k := minf(_place.size.x / picture.x, _place.size.y / picture.y)
	_attic.scale = Vector2.ONE * k
	_attic.position = (_place.size - picture * k) * 0.5

func _start() -> void:
	if _flight:
		_flight.kill()
	_at = _board.start
	_got = 0
	_pulled = 0
	_swipes = 0
	_next = -1
	_bat.position = _spot(_at)
	_bat.modulate = Color.WHITE
	_bat.scale = Vector2.ONE
	%Title.text = NAME
	_hint.text = HOW
	_show_state()

func _show_state() -> void:
	for i in DailyBoard.DROPS:
		_drops[i].visible = not _got & 1 << i
		_icons[i].self_modulate = Color.WHITE if _got & 1 << i else NOT_YET
	_show_windows(_pulled)

func _show_windows(pulled: int) -> void:
	for at: int in _windows:
		_windows[at].texture = SUNBEAM if _board.cells[at] == DailyBoard.Cell.SUN + pulled else SHUTTER

func _process(delta: float) -> void:
	_time += delta
	_bat.frame = int(_time * 14.0) % 8
	if _cord and not _swinging:   # it hangs there to be pulled
		_cord.rotation = sin(_time * 2.5) * 0.09
	if _glove.visible:
		var k := fmod(_time, 1.5) / 1.5
		_glove.position = _spot(_at) + Vector2(DailyBoard.SWIPES[_first]) * CELL * 1.7 * smoothstep(0.15, 0.7, k) + Vector2(20, 60)
		_glove.modulate.a = 1.0 - smoothstep(0.75, 0.95, k)

func _on_touch(event: InputEvent) -> void:
	if event is InputEventMouseButton:   # a finger arrives as one, too
		_finger = event.position if event.pressed else Vector2.INF
	elif event is InputEventMouseMotion and _finger.is_finite():
		var way: Vector2 = event.position - _finger
		if way.length() >= SWIPE_LENGTH:
			_finger = Vector2.INF   # one swipe per touch
			_swipe(DailyBoard.SWIPES.find(Vector2i(int(signf(way.x)), 0) if absf(way.x) > absf(way.y) else Vector2i(0, int(signf(way.y)))))

func _input(event: InputEvent) -> void:
	for i in 4:   # the arrow keys, in the order of DailyBoard.SWIPES
		if event.is_action_pressed(["ui_up", "ui_right", "ui_down", "ui_left"][i]):
			get_viewport().set_input_as_handled()
			_swipe(i)

func _swipe(swipe: int) -> void:
	if _got == DailyBoard.ALL:
		return
	_glove.hide()
	if _flight and _flight.is_running():
		_next = swipe
		return
	var slide := _board.slide(_at, _pulled, swipe)
	var pulled := _pulled
	_flight = create_tween()
	if slide.way.is_empty():   # a wall right beside him
		_audio.play_sfx(BUMP)
		_flight.tween_property(_bat, "position", _spot(_at) + Vector2(DailyBoard.SWIPES[swipe]) * 16.0, 0.06)
		_flight.tween_property(_bat, "position", _spot(_at), 0.1)
	else:
		_audio.play_sfx(WINGS)
	for at: int in slide.way:
		_flight.tween_property(_bat, "position", _spot(at), CELL_TIME)
		var i := _board.drops.find(at)
		if i >= 0 and not _got & 1 << i:
			_flight.tween_callback(_take.bind(i))
		if _board.cells[at] == DailyBoard.Cell.CORD:
			pulled = 1 - pulled
			_flight.tween_callback(_pull.bind(pulled))
	if slide.burnt:   # back to where he was, and so are the drops and the cord of this swipe
		_flight.tween_callback(_audio.play_sfx.bind(BURN))
		_flight.tween_property(_bat, "modulate", BURNT, 0.12)
		_flight.tween_interval(0.1)
		_flight.tween_property(_bat, "position", _spot(_at), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_flight.parallel().tween_property(_bat, "modulate", Color.WHITE, 0.35)
	elif not slide.way.is_empty():
		_at = slide.way[-1]
		_got |= slide.got
		_pulled = slide.pulled
		_swipes += 1
		if _board.cells[_at] == DailyBoard.Cell.WEB:
			_flight.tween_callback(_audio.play_sfx.bind(STUCK))
		_flight.tween_property(_bat, "scale", Vector2(0.72, 1.2) if swipe % 2 else Vector2(1.2, 0.72), 0.05)   # flat against what stopped him
		_flight.tween_property(_bat, "scale", Vector2.ONE, 0.12)
	_flight.tween_callback(_land)

func _take(i: int) -> void:
	_drops[i].hide()
	_icons[i].self_modulate = Color.WHITE
	_audio.play_sfx(TAKE)

## He flies over the cord: it swings, all shutters turn.
func _pull(pulled: int) -> void:
	_audio.play_sfx(CLATTER)
	_show_windows(pulled)
	_swinging = true
	var tw := create_tween()
	tw.tween_property(_cord, "rotation", 0.5, 0.08)
	tw.tween_property(_cord, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _swinging = false)

func _land() -> void:
	_show_state()
	if _got == DailyBoard.ALL:
		_audio.play_sfx(WIN)
		var fewest := _board.solve().size()
		%Title.text = tr("Solved! +%d drops") % DailyBoard.DROPS if DailyChallenge.win(_save, _date) else tr("Solved!")
		_hint.text = tr("%d swipes, nobody does it with fewer!") % fewest if _swipes == fewest else tr("You took %d swipes. It can be done in %d.") % [_swipes, fewest]
		%CloseButton.grab_focus()
	elif _next >= 0:
		var swipe := _next
		_next = -1
		_swipe.call_deferred(swipe)   # this flight ends first
