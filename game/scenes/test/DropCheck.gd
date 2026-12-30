extends SceneTree
## Drops of blood in the real level 1: picked up, each one sounds a step higher, sparkles and flies into the top bar; with
## reduced motion only the number changes; "back to last sun turn" keeps them; the win saves the number and shows it.
## First the key of level 3: taken after the last sun turn, it is still his and in the top bar when he dies and goes back.
## It plays on the save it finds: give it a folder of its own (APPDATA).
## godot --headless --path . --script res://game/scenes/test/DropCheck.gd   (exit 0 = pass, about 25 s)

const LEVEL := "res://game/scenes/gameplay/shadow_run/levels/Intro01.tscn"
const KEY_LEVEL := "res://game/scenes/gameplay/shadow_run/levels/Intro03.tscn"

var _bad := 0
var _audio: AudioManager
var _scene: SceneManager

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout

## The level once he can walk, `old` = the feature of the run before it.
func _playing(old: ShadowRunFeature = null) -> ShadowRunFeature:
	while true:
		await process_frame
		var f := current_scene.get_node_or_null("Game/ShadowRunFeature") as ShadowRunFeature if current_scene else null
		if f == null or f == old:
			continue
		if f.is_story_card_open():
			f.close_story_card()
		if f.run_camera and f.run_camera.is_intro_playing():
			f.run_camera.skip_intro(true)
		if f.is_running() and f.state == ShadowRunFeature.LevelState.PLAYING and not _scene.is_loading():
			f.sensor.set_active(false)
			return f
	return null

## Is the drop's sound playing, `nth` steps up the scale?
func _sounds(nth: int) -> bool:
	return _audio._sfx_pool.any(func(p: AudioStreamPlayer) -> bool:
		return p.playing and p.stream.resource_path.ends_with("/drop.wav") and is_equal_approx(p.pitch_scale, RunFeedback._semitones(RunFeedback.SUN_NOTES[nth])))

func _run() -> void:
	var registry := root.get_node("ServiceRegistry")
	if not registry.has_service(&"game"):
		var services: Node = load("res://game/autoloads/GameService.gd").new()
		services.name = "GameService"
		root.add_child(services)
	_audio = registry.get_service(&"audio")
	_scene = registry.get_service(&"scene")
	var save := registry.get_service(&"save") as SaveManager
	UiMotion.reduced = false
	_scene.go_to(KEY_LEVEL)
	var f := await _playing()
	var key: TextureRect = f.hud._key_icon
	_check(key.is_visible_in_tree() and key.modulate != Color.WHITE, "level 3: the key in the top bar is dark")
	f._on_sun_drag_started()
	f.dracula.place_at(f._keys[0].global_position, 0.0)
	await _wait(1.5)
	_check(key.modulate == Color.WHITE, "he takes it: the top bar shows it")
	f.force_death()
	while not f._ui.current() is GameOverPanel:
		await process_frame
	(f._ui.current() as GameOverPanel).checkpoint_requested.emit()
	f = await _playing(f)
	key = f.hud._key_icon
	_check(f._keys[0].is_collected and f.level.goal.keys_left == 0 and key.is_visible_in_tree() and key.modulate == Color.WHITE,
		"he dies and goes back to the last sun turn: still in the top bar, and the crypt is open")
	_scene.go_to(LEVEL)
	f = await _playing(f)
	var count: Label = f.hud._drops_count
	var flying: TextureRect = f.hud._flying_drop
	_check(f._drops.size() == 3 and f.hud._drops.visible and count.text == "0/3", "three drops, the top bar says %s" % count.text)
	f.dracula.place_at(f._drops[0].global_position, 0.0)
	await _wait(0.2)
	_check(f._drops[0].is_collected and not f._drops[0].visual.visible, "the first one is picked up")
	_check(_sounds(0) and f._fx.sparkle.emitting, "it sounds and sparkles")
	_check(flying.visible and count.text == "0/3", "it flies")
	await _wait(1.0)
	_check(not flying.visible and count.text == "1/3", "and lands: %s" % count.text)
	UiMotion.reduced = true
	f.dracula.place_at(f._drops[1].global_position, 0.0)
	await _wait(0.2)
	_check(_sounds(1) and not flying.visible and count.text == "2/3", "one step higher; reduced motion: only the number changes (%s)" % count.text)
	# The sun turns here; back to that moment. The ring was over half before: that goal is gone for this try.
	f._on_exposure_changed(60.0)
	f.dracula.place_at(f.level.start.global_position, 0.0)
	await _wait(0.2)
	f._on_sun_drag_started()
	_check(f.has_checkpoint(), "a checkpoint")
	f.retry_from_checkpoint()
	f = await _playing(f)
	_check(f.hud._drops_count.text == "2/3" and f._count_drops() == 2 and not f._drops[1].visual.visible and f._drops[2].visual.visible,
		"back to the last sun turn: still %s" % f.hud._drops_count.text)
	f.dracula.place_at(f.level.goal.global_position, 0.0)
	for i in 1200:
		await process_frame
		if f._ui.current() is LevelCompletePanel:
			break
	var panel := f._ui.current() as LevelCompletePanel
	_check(panel != null and panel._drops.visible and panel._drops_count.text == "2/3", "the win panel shows them")
	save.load_game()   # from the disk
	_check(LevelProgress.reached_goals(save, "intro_first_steps") == 1, "one goal, few sun turns: %d" % LevelProgress.reached_goals(save, "intro_first_steps"))
	_check(LevelProgress.best_drops(save, "intro_first_steps") == 2, "saved: %d" % LevelProgress.best_drops(save, "intro_first_steps"))
	print("DropCheck: %s" % ("PASS" if _bad == 0 else "FAIL (%d)" % _bad))
	quit(1 if _bad > 0 else 0)
