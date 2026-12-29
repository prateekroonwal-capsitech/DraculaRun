class_name PausePanel
extends UIController

## Pause panel. Runs while the tree is paused (PROCESS_MODE_ALWAYS).
## Resume is handled here (GameManager.resume + close); leaving the run is an
## intent for ShadowRunFeature, which owns scene changes.
## Settings opens SettingsPanel on top of it (ShadowRunFeature does that).

signal home_requested
signal retry_requested
signal settings_requested

## The level's three goals (GoalMoons.show_goals()).
@onready var goals: GoalMoons = %Goals
@onready var _resume: Button = %ResumeButton
@onready var _home: Button = %HomeButton
@onready var _restart: Button = %RestartButton
@onready var _settings: Button = %SettingsButton

func _ready() -> void:
	super._ready()
	# Keeps this UI receiving input while the scene tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)   # Center, not Panel: containers reset a child's position
	UiMotion.add_press_feedback(self)
	_resume.pressed.connect(_on_resume_pressed)
	_restart.pressed.connect(func() -> void: retry_requested.emit())
	_home.pressed.connect(func() -> void: home_requested.emit())
	_settings.pressed.connect(func() -> void: settings_requested.emit())
	_resume.grab_focus.call_deferred()

## Tonight's Hunt is on in this level. run = how it goes so far (TonightsHunt.is_kept()).
func show_hunt(hunt: Dictionary, run: Dictionary) -> void:
	var line := "Tonight's hunt"
	var broken := not TonightsHunt.is_kept(hunt, run)
	if broken:
		line += ": too late this time"
	elif int(hunt.rule) == TonightsHunt.Rule.FEWER_TURNS:
		line += ": %d / %d" % [run.turns, run.par - 1]
	%Hunt.show_rule(int(hunt.rule), line, broken)
	%Hunt.show()

func _unhandled_input(event: InputEvent) -> void:
	if _initialized and visible and event.is_action_pressed("pause_run"):
		get_viewport().set_input_as_handled()
		_on_resume_pressed()

func _on_resume_pressed() -> void:
	if _game_manager:
		_game_manager.resume()
	close()
