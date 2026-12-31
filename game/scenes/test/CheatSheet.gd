extends UIController

## The cheats, opened by CheatMenu. Two switches: they last until the game is closed and are never saved. The buttons do their
## thing at once; what they do is real: a level won here is won, the drops can buy capes, and "New player" erases the progress.

const HOME := "res://game/scenes/Home/Home.tscn"
const SURE := "Sure? Tap again to erase everything"

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused under it

func _on_ready() -> void:
	UiMotion.slide_up($Dim, $Center)
	UiMotion.add_press_feedback(self)
	$Dim.gui_input.connect(func(event: InputEvent) -> void:   # a tap beside the sheet closes it
		if event is InputEventMouseButton and event.pressed:
			close())
	%DoneButton.pressed.connect(close)
	%DoneButton.grab_focus.call_deferred()

## `run` = the level that is played, null on the map.
func setup(run: ShadowRunFeature, scene: SceneManager, save: SaveManager) -> void:
	_switch(%OpenRow, HomeScene.all_open, func(on: bool) -> void:
		HomeScene.all_open = on
		if run == null:
			close()
			scene.go_to(HOME))   # draws its gates anew
	_switch(%SafeRow, ShadowSensor.harmless, func(on: bool) -> void:
		ShadowSensor.harmless = on
		VillagerController.blind = on)
	for button: Button in [%KeysButton, %WinButton, %BurnButton]:
		button.disabled = run == null
	_do(%KeysButton, func() -> void: _take_keys(run))
	_do(%WinButton, func() -> void:
		_take_keys(run)
		run.dracula.place_at(run.level.goal.global_position))
	_do(%BurnButton, func() -> void: run.force_death())
	_do(%DropsButton, func() -> void:
		var drops: Dictionary = save.get_value(LevelProgress.DROPS_KEY, {}).duplicate()
		drops["cheat"] = int(drops.get("cheat", 0)) + 10   # beside the levels' own numbers: the purse counts them all
		save.set_value(LevelProgress.DROPS_KEY, drops)
		save.save_game()
		if run == null:
			scene.go_to(HOME))
	%NewButton.pressed.connect(func() -> void:
		if %NewButton.text != SURE:
			%NewButton.text = SURE
			return
		save.clear_all()
		HomeScene.all_open = false
		close()
		scene._launching = true   # as after a fresh start: the terms on the loading screen
		scene.go_to(HOME))

func _switch(row: Button, on: bool, apply: Callable) -> void:
	row.set_pressed_no_signal(on)
	row.text = "On" if on else "Off"
	row.toggled.connect(func(now: bool) -> void:
		row.text = "On" if now else "Off"
		apply.call(now))

func _do(button: Button, cheat: Callable) -> void:
	button.pressed.connect(func() -> void:
		close()
		cheat.call())

func _take_keys(run: ShadowRunFeature) -> void:
	for key: CryptKey in run.level.find_children("*", "CryptKey", true, false):
		key._on_body_entered(null)
