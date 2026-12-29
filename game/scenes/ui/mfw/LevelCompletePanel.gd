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

## Seconds before the first moon lights up, and between two.
@export var moon_wait := Vector2(0.45, 0.35)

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

func show_result(level_title: String, level_number: int, has_next: bool) -> void:
	_level.text = "Level %d · %s" % [level_number, level_title]
	_next.text = "Next level" if has_next else "Finish"
