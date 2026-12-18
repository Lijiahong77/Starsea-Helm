extends SceneTree
var failed := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1
func key(code: Key, down: bool, repeat := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	e.echo = repeat
	root.push_input(e, true)
func tap(code: Key) -> void:
	key(code, true); key(code, false)
func button(code: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var g = current_scene
	if not g.has_node("PauseHelp"): quit(1); return
	tap(KEY_B); tap(KEY_P); tap(KEY_ESCAPE); tap(KEY_P)
	check(g._refit.visible and not paused, "refit survives paused Escape")
	tap(KEY_ESCAPE); tap(KEY_SPACE); tap(KEY_2)
	var graphical := DisplayServer.get_name() != "headless"
	if graphical:
		button(MOUSE_BUTTON_RIGHT)
		check(g._main_control, "native mouse takeover before pause")
	g.trial_auto_enabled = false
	var round_ = g._fire_sub_gun()
	if round_ == null: quit(1); return
	var enemy = g.get_node("Interceptors").get_child(0)
	var marker: Vector3 = enemy.global_position
	var start: Vector3 = round_.global_position
	var aim: Transform3D = g.camera.global_transform
	var cooldown: float = g._manual_cooldowns.port_0
	var rounds: int = g.get_node("TrialProjectiles").get_child_count()
	var view: int = g._view_index
	key(KEY_P, true); key(KEY_P, true, true)
	tap(KEY_3); button(MOUSE_BUTTON_LEFT); button(MOUSE_BUTTON_RIGHT)
	for i in 32: await process_frame
	check(paused and g.get_node("PauseHelp").visible and enemy.global_position == marker and round_.global_position == start and g._manual_cooldowns.port_0 == cooldown, "pause freezes enemies, live round and cooldown; held P stays paused")
	key(KEY_P, false); tap(KEY_P)
	check(not paused and g._view_index == view and g.camera.global_transform == aim and (not graphical or g._main_control) and g.get_node("TrialProjectiles").get_child_count() == rounds, "resume retains seat and aim without an extra shot")
	for i in 4: await physics_frame
	check(round_.global_position != start, "same round continues")
	for e in g.get_node("Interceptors").get_children(): e.take_trial_damage(99999.0)
	tap(KEY_P)
	var t: float = g._voyage_timer
	for i in 150: await process_frame
	check(g.voyage_phase == "cruise" and g._voyage_timer == t, "transit countdown paused")
	tap(KEY_P); tap(KEY_SPACE); tap(KEY_SPACE)
	check(g.voyage_phase == "docked", "reached berth")
	tap(KEY_P); key(KEY_SPACE, true); tap(KEY_P); key(KEY_SPACE, true, true)
	check(not paused and g.voyage_phase == "docked", "held Space from pause cannot depart")
	key(KEY_SPACE, false); tap(KEY_SPACE)
	check(g._wave_active() and g.progression.wave_index == 2, "fresh Space departs once")
	print("PAUSE_HELP failures=", failed)
	quit(failed)
