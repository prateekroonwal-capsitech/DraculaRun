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
@onready var _drops: HBoxContainer = %Drops
@onready var _drops_count: Label = %DropsCount
@onready var _cape: HBoxContainer = %Cape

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
func show_goals(goals: Array, reached: int, par: int) -> void:
	_moons.show_goals(goals, 0, par)
	_moons.light_up(reached, moon_wait)

## Drops of blood found in this run; hidden in a level without any.
func show_drops(found: int, total: int) -> void:
	_drops.visible = total > 0
	_drops_count.text = "%d/%d" % [found, total]

## The next cape and the drops it still needs (Wardrobe.news()); {} = all are his.
func show_cape(news: Dictionary) -> void:
	_cape.visible = not news.is_empty()
	if _cape.visible:
		%CapeText.text = news.text
		%CapePicture.texture = news.picture

func show_result(level_title: String, level_number: int, has_next: bool) -> void:
	_home.visible = has_next   # the last level: only "Finish", which leads to the map anyway
	_retry.visible = has_next
	_level.text = tr("Level %d · %s") % [level_number, tr(level_title)]
	_next.text = tr("Next level") if has_next else tr("Finish")

## The phone's back key: the run is over, so it leads to the map (closed, the sheet left him in a level that is finished).
func close() -> void:
	home_requested.emit()
