class_name HuntPanel
extends UIController

## Tonight's Hunt, a sheet over the map: the level, the rule, the seven candles and Play.
## The opener calls setup() right after pushing it.

signal play_requested

@onready var _play: Button = %PlayButton
@onready var _close: Button = %CloseButton

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the map is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	$Dim.gui_input.connect(_on_dim_input)
	_play.pressed.connect(func() -> void: play_requested.emit())
	_close.pressed.connect(close)

## `hunt` = TonightsHunt.tonight(), `index` = its level's place in the catalog.
func setup(save: SaveManager, hunt: Dictionary, entry: LevelCatalogEntry, index: int) -> void:
	%Thumb.texture = entry.thumbnail
	%LevelNumber.text = "Level %d" % (index + 1)
	%LevelName.text = entry.display_name
	%Rule.show_rule(int(hunt.rule))
	%Candles.show_lit(TonightsHunt.candles(save))
	%Prize.text = Wardrobe.hunt_prize(save)
	%Won.visible = hunt.won
	_play.visible = not hunt.won
	_close.text = "Done" if hunt.won else "Not tonight"
	(_close if hunt.won else _play).grab_focus.call_deferred()

## A tap beside the sheet closes it.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:   # a finger arrives as one, too
		close()
