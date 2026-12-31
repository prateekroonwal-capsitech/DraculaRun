class_name TermsPanel
extends UIController

## Terms & Policy: the first thing on the map for a player who has not accepted them yet. Two buttons open the pages in the browser;
## only Accept closes the sheet, for good. The opener calls setup() right after pushing it.

const ACCEPTED_KEY := "terms_accepted"
const TERMS_URL := "https://thegamewise.com/terms-and-conditions"
const POLICY_URL := "https://thegamewise.com/privacy-policy"

@onready var _accept: Button = %AcceptButton

var _save: SaveManager

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the map is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	%TermsButton.pressed.connect(OS.shell_open.bind(TERMS_URL))
	%PolicyButton.pressed.connect(OS.shell_open.bind(POLICY_URL))
	_accept.pressed.connect(_on_accept_pressed)
	_accept.grab_focus.call_deferred()

func setup(save: SaveManager) -> void:
	_save = save

## The phone's back key: not past the terms, only out of the game.
func close() -> void:
	_ui_manager.show_exit_confirmation()

func _on_accept_pressed() -> void:
	_save.set_value(ACCEPTED_KEY, true)
	_save.save_game()
	_ui_manager.pop()
