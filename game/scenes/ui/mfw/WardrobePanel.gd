class_name WardrobePanel
extends UIController

## His wardrobe, a sheet over the map: one tap puts a won cape on and saves it, the others say what is missing.
## The opener calls setup() right after pushing it.

const CLOAK := preload("res://game/assets/audio/sfx/cloak.wav")
const NOT_WON_TINT := Color(0.62, 0.56, 0.72)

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

func setup(save: SaveManager, all_moons: int) -> void:
	_save = save
	%Moons.text = "%d/%d" % [LevelProgress.total_moons(save), all_moons]
	for i in Wardrobe.CAPES.size():
		var cape := Wardrobe.CAPES[i]
		var row := _rows.get_child(i) as Button
		row.get_node("Picture").texture = cape.picture
		row.get_node("Words/Name").text = cape.name.capitalize()
		row.get_node("Words/Line").text = cape.line
		row.pressed.connect(_wear.bind(cape))
	_show_states()
	Wardrobe.mark_shown(save)

func _show_states() -> void:
	for i in Wardrobe.CAPES.size():
		var cape := Wardrobe.CAPES[i]
		var row := _rows.get_child(i) as Button
		var won := Wardrobe.is_won(_save, cape)
		var worn := cape == Wardrobe.worn(_save)
		row.disabled = not won
		row.set_pressed_no_signal(worn)
		row.get_node("Picture").self_modulate = Color.WHITE if won else NOT_WON_TINT
		row.get_node("State").text = "Worn" if worn else "Tap to wear" if won else Wardrobe.price(_save, cape)

func _wear(cape: Dictionary) -> void:
	if cape == Wardrobe.worn(_save):
		return
	Wardrobe.wear(_save, cape)
	_audio.play_sfx(CLOAK)
	_show_states()

## A tap beside the sheet closes it.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:   # a finger arrives as one, too
		close()
