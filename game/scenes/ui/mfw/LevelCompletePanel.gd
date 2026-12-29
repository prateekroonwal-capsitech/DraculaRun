class_name LevelCompletePanel
extends UIController

## Level Complete panel (pushed by ShadowRunFeature through UIManager.push_packed).
## Dumb view: shows the result and emits intents; the feature owns scene changes.

signal next_requested
signal retry_requested
signal home_requested
## A moon lit up (0 = the first): RunFeedback plays its note.
signal moon_shown(nth: int)

@onready var _level: Label = %Subtitle
@onready var _next: Button = %NextButton
@onready var _retry: Button = %RetryButton
@onready var _home: Button = %HomeButton
@onready var _moons: GoalMoons = %Moons
@onready var _score: Label = %Score
@onready var _drops: HBoxContainer = %Drops
@onready var _drops_count: Label = %DropsCount
@onready var _cape: HBoxContainer = %Cape

## Seconds before the first moon lights up, and between two.
@export var moon_wait := Vector2(0.45, 0.35)
## Seconds before Tonight's Hunt lights its candle: after the moons.
@export var candle_wait: float = 1.8
const CANDLE := preload("res://game/assets/audio/sfx/candle.wav")

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)   # Center, not Panel: containers reset a child's position
	UiMotion.add_press_feedback(self)
	_moons.moon_shown.connect(moon_shown.emit)
	_next.pressed.connect(func() -> void: next_requested.emit())
	_retry.pressed.connect(func() -> void: retry_requested.emit())
	_home.pressed.connect(func() -> void: home_requested.emit())
	_next.grab_focus.call_deferred()

## The three goals; the reached ones (in this run or before) light up one after another.
## best > 0 adds the fewest turns possible (shown on replays, after the first clear).
func show_goals(goals: Array, reached: int, sun_turns: int, par: int, best: int = 0) -> void:
	_moons.show_goals(goals, 0, sun_turns, par)
	_moons.light_up(reached, moon_wait)
	_score.visible = best > 0
	_score.text = "Fewest sun turns possible: %d" % best

## Drops of blood found in this run, and the best run if that one was better; hidden in a level without any.
func show_drops(found: int, total: int, best: int) -> void:
	_drops.visible = total > 0
	_drops_count.text = "%d/%d" % [found, total]
	if best > found:
		_drops_count.text += " · best %d/%d" % [best, total]

## Tonight's Hunt was on in this level. candles = how many burn now, lit = the last of them only since this run.
func show_hunt(won: bool, candles: int, lit: bool) -> void:
	%Hunt.show()
	%HuntText.text = "Hunt won" if won else "Tonight's hunt: not won"
	%HuntCandles.visible = won
	%HuntCandles.show_lit(candles - int(lit))
	if lit:
		var tw := create_tween()
		tw.tween_interval(candle_wait)
		tw.tween_callback(func() -> void:
			%HuntCandles.light(candles)
			_audio.play_sfx(CANDLE))

## What the moons bring him next, or the cape this run has won (Wardrobe.news()); {} = nothing left to win.
func show_cape(news: Dictionary) -> void:
	_cape.visible = not news.is_empty()
	if _cape.visible:
		%CapeText.text = news.text
		%CapePicture.texture = news.picture
		%CapePicture.visible = news.picture != null

func show_result(level_title: String, level_number: int, has_next: bool) -> void:
	_level.text = "Level %d · %s" % [level_number, level_title]
	_next.text = "Next level" if has_next else "Finish"
