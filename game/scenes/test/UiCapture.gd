extends SceneTree

## Renders each UI screen to PNG for a visual check at phone sizes (needs a display, not --headless).
## godot --path . --resolution 540x960 -s res://game/scenes/test/UiCapture.gd -- --out=C:/tmp/ui
const SCREENS := [
	"res://game/scenes/Home/Home.tscn",
	"res://game/scenes/ui/mfw/PausePanel.tscn",
	"res://game/scenes/ui/mfw/SettingsPanel.tscn",
	"res://game/scenes/ui/mfw/CreditsPanel.tscn",
	"res://game/scenes/ui/mfw/TermsPanel.tscn",
	"res://game/scenes/ui/mfw/GameOverPanel.tscn",
	"res://game/scenes/ui/mfw/LevelCompletePanel.tscn",
	"res://game/scenes/ui/mfw/ExitConfirmPanel.tscn",
	"res://game/scenes/ui/mfw/ShadowRunHUD.tscn",
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "user://ui_capture"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.2, 0.15)  # stands in for the 3D level behind overlays
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	for path in SCREENS:
		var node: Node = load(path).instantiate()
		root.add_child(node)
		if node is UIController:
			node.inject_services(root.get_node("ServiceRegistry"))
		if node is CanvasItem:
			node.visible = true
		for i in 60:   # ~1 s: let UiMotion open/stagger tweens finish
			await process_frame
		var file := "%s/%s.png" % [out, path.get_file().get_basename()]
		root.get_texture().get_image().save_png(file)
		print("saved ", file)
		node.queue_free()
		await process_frame
	quit(0)
