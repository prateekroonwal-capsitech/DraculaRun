extends SceneTree

## Autosave check (headless): the DataManager nodes live under one parent (as GameService
## builds them, not as /root autoloads); losing focus must still save dirty data.
##   godot --headless --path . -s res://game/scenes/test/AutosaveCheck.gd

const DM := "res://addons/datamanager/autoload/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var parent := Node.new()
	parent.name = "GameServiceStandIn"
	root.add_child(parent)
	for pair in [["Config.gd", "DataManagerConfig"], ["Signals.gd", "DataManagerSignals"],
			["SyncManager.gd", "SyncManager"], ["DataManager.gd", "DataManager"]]:
		var node: Node = load(DM + pair[0]).new()
		node.name = pair[1]
		parent.add_child(node)
	await process_frame
	await process_frame
	var dm: Node = parent.get_node("DataManager")
	var repo = dm.settings_repo
	repo.mark_dirty()
	dm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var ok: bool = dm._companion("DataManagerConfig") != null and not repo.is_dirty()
	print("AutosaveCheck: %s (config found: %s, still dirty: %s)" % [
		"PASS" if ok else "FAIL", dm._companion("DataManagerConfig") != null, repo.is_dirty()])
	quit(0 if ok else 1)
