class_name CreditsPanel
extends UIController

## Credits, opened from Settings: who made the sounds and the lettering (docs/DOWNLOADS.md: a new download gets its maker here too),
## and the licence the engine asks to be shown.

@onready var _done: Button = %DoneButton

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	%Licence.text = Engine.get_license_text()
	_done.pressed.connect(close)
	_done.grab_focus.call_deferred()
