extends CanvasLayer

## The testers' "Cheats" button, on the map (in the sky, under the name) and in a level (bottom left corner). GameService adds it.
## ONE CLICK switches it on or off for the next build: the tick "Enabled" in the Inspector of CheatMenu.tscn.
## A build without this folder has no cheats at all (the export preset "Play Store" leaves game/scenes/test out),
## so nothing in the game may name this script.

@export var enabled: bool = true
@export var sheet: PackedScene

const LEFT := 40.0
const UNDER_TOP_BAR := 60.0   # px, on the map: over the road a gate could lie under it
const OVER_EDGE := 24.0       # px over the bottom of the play view, in a level

@onready var _button: Button = %CheatsButton

var _scene: SceneManager
var _ui: UIManager

func _ready() -> void:
	if not enabled:
		queue_free()
		return
	var registry := get_tree().root.get_node("ServiceRegistry")   # for testers only: it may
	_scene = registry.get_service(&"scene")
	_ui = registry.get_service(&"ui")
	_button.pressed.connect(_open)

func _process(_delta: float) -> void:
	var level := _level()
	var home := get_tree().current_scene as HomeScene
	_button.visible = not _scene.is_loading() and (home != null or (level != null and level.state == ShadowRunFeature.LevelState.PLAYING))
	if home:
		_button.position = Vector2(LEFT, home._settings.get_global_rect().end.y + UNDER_TOP_BAR)
	elif level:
		_button.position = Vector2(LEFT, level.hud.get_play_view_rect().end.y - OVER_EDGE - _button.size.y)
	_button.text = "Cheats: on" if HomeScene.all_open or ShadowSensor.harmless else "Cheats"   # so that nobody reports an open gate as a bug

func _level() -> ShadowRunFeature:
	var here := get_tree().current_scene
	return here.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if here else null

func _open() -> void:
	if _ui.current() or _scene.is_loading():
		return
	get_tree().paused = true
	_ui.push_packed(sheet)
	var panel := _ui.current()
	panel.tree_exited.connect(func() -> void:
		if is_inside_tree():   # false while the app quits
			get_tree().paused = false)
	panel.setup(_level(), _scene, get_tree().root.get_node("ServiceRegistry").get_service(&"save"))
