extends SceneTree
## Real-time Dummy mixer. Use a disposable prefs file; never change the player's saved mix.
var failed := 0
var capture := AudioEffectCapture.new()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1
func tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)
func peak(seconds: float) -> Vector2:
	capture.clear_buffer()
	await create_timer(seconds).timeout
	var n := capture.get_frames_available()
	check(n > 0, "live mixer frames")
	var pair := Vector2.ZERO
	for frame in capture.get_buffer(n): pair = pair.max(frame.abs())
	return pair
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game = current_scene
	if not game.has_method("_audible_shot"): quit(1); return
	var a = game.bridge_audio
	a.prefs_path = "user://audio-probe-%d.cfg" % OS.get_process_id()
	a.level = 80
	a.muted = false
	a._apply_mix()
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0, capture)
	game.trial_auto_enabled = false
	tap(KEY_SPACE)
	for enemy in game.get_node("Interceptors").get_children(): enemy.set_physics_process(false)
	await create_timer(0.35).timeout
	game._fire_main_gun()
	var shell := await peak(0.15)
	game.enemy_factory.jammer_hit.emit("port_0")
	var jam := await peak(0.16)
	var pos: float = a.alarm.get_playback_position()
	game.enemy_factory.jammer_hit.emit("port_0")
	check(pos > 0.03 and a.alarm.get_playback_position() >= pos - 0.02, "refresh does not restart jam")
	game.enemy_factory.turret_hit.emit("starboard_0", 9999.0)
	game._fire_main_gun()
	check(not a.shot.playing, "loss pre-empts fire")
	var loss := await peak(0.22)
	print("MIX shot=", shell, " port jam=", jam, " starboard loss=", loss)
	check(shell.x > 0.001 and jam.x > 2.0*jam.y and loss.y > 2.0*loss.x and loss.y > shell.y, "gun and two directional alarms reach mixer")
	tap(KEY_MINUS)
	check(a.level == 70 and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.7)), "minus changes master mix")
	tap(KEY_M)
	game.enemy_factory.jammer_hit.emit("main")
	check(AudioServer.is_bus_mute(0) and game._battle_status.text.contains("主炮") and game._battle_status.text.contains("受干扰") and a.caption.text.contains("已静音"), "mute retains socket status and visible volume")
	var fresh = load("res://features/voyage/bridge_audio.gd").new()
	fresh.prefs_path = a.prefs_path
	root.add_child(fresh)
	check(fresh.muted and fresh.level == 70, "new instance restores saved preferences")
	fresh.free()
	tap(KEY_M)
	check(not AudioServer.is_bus_mute(0) and a.level == 70, "unmute restores previous volume")
	game._restart_playable()
	check(not a.alarm.playing and not a.shot.playing, "restart stops combat sounds")
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefs_path))
	print("BRIDGE_AUDIO failures=", failed)
	quit(failed)
