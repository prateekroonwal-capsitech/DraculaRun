extends Node

## Two-finger check (2026-12-23): on every screen, for every two buttons, the one pressed first
## works and the other does nothing, whichever finger lifts first. A finger that is not on a
## button (walking, turning the sun) blocks nothing. The buttons' own actions are cut off first.
##   godot --headless --path . res://game/scenes/test/TwoFingerCheck.tscn
## Test harness only: it may use ServiceRegistry.

const SCREENS := [
	"res://game/scenes/Home/Home.tscn",
	"res://game/scenes/ui/mfw/PausePanel.tscn",
	"res://game/scenes/ui/mfw/SettingsPanel.tscn",
	"res://game/scenes/ui/mfw/CreditsPanel.tscn",
	"res://game/scenes/ui/mfw/TermsPanel.tscn",
	"res://game/scenes/ui/mfw/GameOverPanel.tscn",
	"res://game/scenes/ui/mfw/LevelCompletePanel.tscn",
	"res://game/scenes/ui/mfw/ExitConfirmPanel.tscn",
	"res://game/scenes/ui/mfw/StoryCard.tscn",
	"res://game/scenes/ui/mfw/ShadowRunHUD.tscn",
]

var _bad := 0
var _hits: Array[BaseButton] = []

func _ready() -> void:
	var registry := get_tree().root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		get_tree().root.add_child.call_deferred(services)
		await _frames(5)
	for path: String in SCREENS:
		await _check_screen(path, registry)
	print("TwoFingerCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d problems)" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

func _check_screen(path: String, registry: Node) -> void:
	var screen: Control = load(path).instantiate()
	add_child(screen)
	if screen is UIController:
		screen.inject_services(registry)
	screen.show()
	if screen is ShadowRunHUD:
		screen.set_controls_enabled(true)
		screen.set_hide_button(1)
	if screen is GameOverPanel:
		screen.show_checkpoint(true)
	await get_tree().create_timer(1.0).timeout   # opening tweens
	var buttons: Array[BaseButton] = []
	for b: BaseButton in screen.find_children("*", "BaseButton", true, false):
		for c in b.pressed.get_connections():
			b.pressed.disconnect(c.callable)
		b.pressed.connect(func() -> void: _hits.append(b))
		if b.is_visible_in_tree() and not b.disabled and (await _press([b])) == [b]:   # reachable on screen
			buttons.append(b)
	await get_tree().create_timer(0.3).timeout
	var rest := buttons.map(func(b: BaseButton) -> Vector2: return b.scale)   # map doors are scaled by distance
	var bad_before := _bad
	for a in buttons:
		for b in buttons:
			if a == b:
				continue
			for order: Array in [[0, 1], [1, 0]]:
				var got := await _press([a, b], order)
				if got != [a]:
					_fail("%s held, then %s: %s worked" % [a.name, b.name, got.map(func(x: Node) -> String: return x.name)])
	for b in buttons:
		if (await _press([b, null])) != [b]:
			_fail("%s did not work when another finger touched beside it" % b.name)
		if not screen is ExitConfirmPanel and (await _press([null, b])) != [b]:   # there a touch outside closes it
			_fail("%s did not work beside a finger that is on no button" % b.name)
		if (await _press([b])) != [b]:
			_fail("%s did not work alone afterwards" % b.name)
	await get_tree().create_timer(0.3).timeout
	for i in buttons.size():
		if not buttons[i].scale.is_equal_approx(rest[i]):
			_fail("%s stayed pressed in" % buttons[i].name)
	print("  %s %s: %d buttons" % ["ok  " if _bad == bad_before else "FAIL", path.get_file(), buttons.size()])
	if buttons.is_empty():
		_fail("no button reached on " + path.get_file())
	screen.queue_free()
	await _frames(3)

## Finger i goes down on targets[i] (null: a spot with no button), one after another; then they
## lift in `order`. Returns the buttons that worked.
func _press(targets: Array, order: Array = range(2)) -> Array:
	_hits.clear()
	for i in targets.size():
		await _touch(i, targets[i], true)
	for i: int in order:
		if i < targets.size():
			await _touch(i, targets[i], false)
	return _hits.duplicate()

## The path a real finger takes (Input, then the window), not a direct call.
func _touch(index: int, target: BaseButton, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = down
	t.position = get_tree().root.get_final_transform() * (target.get_global_rect().get_center() if target else Vector2(4, 4))
	Input.parse_input_event(t)
	await _frames(1)

func _fail(msg: String) -> void:
	_bad += 1
	if _bad <= 12:
		print("  FAIL " + msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
