class_name WardrobePanel
extends UIController

## His wardrobe, a sheet over the map: one tap buys a cape he has the drops for, or puts on one that is his; the others say what is missing.
## The opener calls setup() right after pushing it.

const CLOAK := preload("res://game/assets/audio/sfx/cloak.wav")
const BOUGHT := preload("res://game/assets/audio/sfx/chime.wav")
const NOT_HIS_TINT := Color(0.62, 0.56, 0.72)

@onready var _rows: VBoxContainer = %Rows
@onready var _done: Button = %DoneButton

var _save: SaveManager

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the map is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	$Dim.gui_input.connect(_on_dim_input)
	_done.pressed.connect(close)
	_done.grab_focus.call_deferred()

func setup(save: SaveManager) -> void:
	_save = save
	for i in Wardrobe.CAPES.size():
		var cape := Wardrobe.CAPES[i]
		var row := _rows.get_child(i) as Button
		row.visible = i < Wardrobe.on_show().size()
		row.get_node("Picture").texture = cape.picture
		row.get_node("Words/Name").text = tr(cape.name).capitalize()
		row.get_node("Words/Line").text = cape.line
		row.pressed.connect(_tap.bind(cape))
	_show_states()

func _show_states() -> void:
	%Drops.text = str(Wardrobe.purse(_save))
	for i in Wardrobe.CAPES.size():
		var cape := Wardrobe.CAPES[i]
		var row := _rows.get_child(i) as Button
		var his := Wardrobe.is_owned(_save, cape)
		var worn := cape == Wardrobe.worn(_save)
		var n := Wardrobe.missing(_save, cape)
		row.disabled = not his and n > 0
		row.set_pressed_no_signal(worn)
		row.get_node("Picture").self_modulate = Color.WHITE if his else NOT_HIS_TINT
		row.get_node("State").text = tr("Worn") if worn else tr("Tap to wear") if his else tr("Buy for\n%d drops") % cape.drops if n == 0 else tr("1 more\ndrop") if n == 1 else tr("%d more\ndrops") % n

func _tap(cape: Dictionary) -> void:
	if cape == Wardrobe.worn(_save):
		return
	if Wardrobe.is_owned(_save, cape):
		Wardrobe.wear(_save, cape)
	elif Wardrobe.buy(_save, cape):
		_audio.play_sfx(BOUGHT)
	_audio.play_sfx(CLOAK)
	_show_states()

## A tap beside the sheet closes it.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:   # a finger arrives as one, too
		close()
