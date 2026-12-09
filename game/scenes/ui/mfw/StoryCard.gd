class_name StoryCard
extends UIController

## StoryCard — full-screen storybook card: an act opening (ShadowLevel.act_title, shown once
## per save) or the night ending after the last level. Dumb view: show_card() fills it, a tap
## or the button emits continue_requested; the feature pops it and decides what follows.

signal continue_requested

@onready var _art: TextureRect = %Art
@onready var _kicker: Label = %Kicker
@onready var _title: Label = %CardTitle
@onready var _body: Label = %Body
@onready var _button: Button = %ContinueButton

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_button.pressed.connect(func() -> void: continue_requested.emit())
	_button.grab_focus.call_deferred()

func show_card(art: Texture2D, kicker: String, title: String, body: String, button_text: String = "Continue") -> void:
	_art.texture = art
	_art.visible = art != null
	_kicker.text = kicker
	_title.text = title
	_body.text = body
	_button.text = button_text
