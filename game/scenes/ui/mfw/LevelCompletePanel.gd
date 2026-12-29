class_name LevelCompletePanel
extends UIController

## Level Complete panel (pushed by ShadowRunFeature through UIManager.push_packed).
## Dumb view: shows the result and emits intents; the feature owns scene changes.

signal next_requested
signal retry_requested
signal home_requested
## A moon lit up (0 = the first): RunFeedback plays its note.
signal moon_shown(index: int)

@onready var _level: Label = %Subtitle
@onready var _next: Button = %NextButton
@onready var _retry: Button = %RetryButton
@onready var _home: Button = %HomeButton
@onready var _moons: HBoxContainer = %Moons
@onready var _score: Label = %Score
@onready var _bat: Label = %BatLine
@onready var _drops: HBoxContainer = %Drops
@onready var _drops_count: Label = %DropsCount

@export var moon_lit: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_lit.png")
@export var moon_dim: Texture2D = preload("res://game/assets/sprites/single/ui/score/moon_dim.png")
## Seconds before the first moon lights up, and between two.
@export var moon_wait := Vector2(0.45, 0.35)

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)   # Center, not Panel: containers reset a child's position
	UiMotion.add_press_feedback(self)
	_next.pressed.connect(func() -> void: next_requested.emit())
	_retry.pressed.connect(func() -> void: retry_requested.emit())
	_home.pressed.connect(func() -> void: home_requested.emit())
	_next.grab_focus.call_deferred()

## Moons lit one after another for the score (1-3) and the sun-turn line; par 0 (auto sun) hides the line.
## best > 0 adds the fewest turns possible (shown on replays, after the first clear).
func show_score(stars: int, sun_turns: int, par: int, best: int = 0) -> void:
	var moons := _moons.get_children()
	var tw := create_tween()
	tw.tween_interval(moon_wait.x)
	for i in moons.size():
		(moons[i] as TextureRect).texture = moon_dim
		if i < stars:
			tw.tween_callback(_light_moon.bind(moons[i], i))
			tw.tween_interval(moon_wait.y)
	_score.visible = par > 0
	_score.text = "Sun turns: %d / par %d" % [sun_turns, par]
	if best > 0:
		_score.text += "\nBest possible: %d" % best

func _light_moon(moon: TextureRect, i: int) -> void:
	moon.texture = moon_lit
	moon_shown.emit(i)
	if UiMotion.reduced:
		return
	moon.offset_transform_enabled = true   # not `scale`: the row resets that
	moon.offset_transform_scale = Vector2.ONE * 1.7
	moon.create_tween().tween_property(moon, "offset_transform_scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The level's lost bat: found (this run or before) or still out there; hidden with no bat.
func show_bat(level_has_bat: bool, found: bool) -> void:
	_bat.visible = level_has_bat
	_bat.text = "Lost bat found" if found else "A lost bat is still out there"
	_bat.modulate = Color(1.0, 0.86, 0.5) if found else Color(0.75, 0.7, 0.8)

## Drops of blood found in this run, and the best run if that one was better; hidden in a level without any.
func show_drops(found: int, total: int, best: int) -> void:
	_drops.visible = total > 0
	_drops_count.text = "%d/%d" % [found, total]
	if best > found:
		_drops_count.text += " · best %d/%d" % [best, total]

func show_result(level_title: String, level_number: int, has_next: bool) -> void:
	_level.text = "Level %d · %s" % [level_number, level_title]
	_next.text = "Next level" if has_next else "Finish"
