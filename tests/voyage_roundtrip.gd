extends SceneTree
const Dock := preload("res://tests/voyage_arrival.gd")
var failed := 0
var game
var launched := {}
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1
func key(code: Key, pressed: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	e.echo = echo
	root.push_input(e, true)
func tap(code: Key) -> void:
	key(code, true)
	key(code, false)
func kill_all() -> void:
	for enemy in game.get_node("Interceptors").get_children(): enemy.take_trial_damage(99999.0)
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	game = current_scene
	if not game.has_method("preview_next_wave"):
		print("FAIL no voyage integration in default scene")
		quit(1); return
	game.playable_wave_started.connect(func(_index, composition): launched = composition.duplicate(true))
	check(game.instructions.text.contains("下一座维修站") and not game.instructions.text.contains("左键发射"), "departure shows destination before weapon instructions")
	tap(KEY_SPACE)
	tap(KEY_5)
	check(game.instructions.text.contains("只能观察") and not game.instructions.text.contains("接管"), "aft feed does not advertise a gun")
	tap(KEY_2)
	check(game.instructions.text.contains("左舷 1 号") and game.instructions.text.contains("右键接管"), "port observer gets the local control prompt")
	tap(KEY_1)
	game.trial_auto_enabled = false
	game.enemy_factory.turret_hit.emit("port_0", 12.0)
	game.enemy_factory.turret_hit.emit("dorsal_0", 9999.0)
	game.enemy_factory.jammer_hit.emit("main")
	game.enemy_factory.jammer_hit.emit("port_1") # Empty mount cannot record a hit.
	game._process(game.progression.support_trial.jammer_duration + 0.2)
	kill_all()
	var d: Dictionary = game.last_damage_report.duplicate(true)
	check(game.voyage_phase == "cruise" and d.size() == 7, "clear freezes seven physical mount records")
	check(d.port_0.status == "damaged" and d.port_0.start_hp - d.port_0.end_hp == 12 and d.dorsal_0.status == "lost", "live damage and lost mount")
	check(d.main.status == "jammed" and not game.is_turret_jammed("main") and d.port_1.status == "empty" and not d.port_1.jammed and d.starboard_0.status == "intact", "expired real interference, intact and empty kept distinct")
	tap(KEY_B)
	check(not game.dock_console.is_visible_in_tree() and not game._refit.visible, "no fitting during transit")
	key(KEY_SPACE, true)
	check(game.voyage_phase == "approach", "space skips only cruise")
	key(KEY_SPACE, true, true)
	check(game.voyage_phase == "approach", "held key does not skip approach")
	for tick in 500:
		if game.voyage_phase == "docked": break
		await process_frame
	key(KEY_SPACE, true, true)
	check(game.voyage_phase == "docked" and not game._wave_active() and game.progression.wave_index == 1, "automatic docking while space held never launches")
	key(KEY_SPACE, false)
	var hud = game.dock_console
	if not hud.is_visible_in_tree(): check(false, "dock console absent at first landing"); quit(failed); return
	var berth := Dock.labels(hud.side)
	var forecast := Dock.below(berth, "下段预警")
	check(not game._wave_reward_summary.is_empty() and Dock.below(berth, "本段所得") == game._wave_reward_summary and forecast.contains("识别到"), "visible separated reward and forecast")
	var expected: Dictionary = game.preview_next_wave()
	tap(KEY_B)
	check(hud.is_visible_in_tree() and Dock.press(hud, "Slot_port_1") and not game._refit.is_visible_in_tree() and not game.voyage_panel.is_visible_in_tree(), "B opens selectable dock sockets without a legacy overlay")
	tap(KEY_ESCAPE)
	check(Dock.below(Dock.labels(hud.side), "下段预警") == forecast and game.last_damage_report == d and not game._wave_active(), "returning from fitting does not depart or change report or forecast")
	tap(KEY_SPACE)
	check(game.voyage_phase == "battle" and game._turret_health.dorsal_0 == d.dorsal_0.start_hp and launched == expected and game._alive.size() == launched.total, "new press launches forecast exactly once; guns repaired")
	kill_all()
	for tick in 600:
		if game.voyage_phase == "docked": break
		await process_frame
	var work_log := Dock.press(hud, "WorkLog")
	var report := "\n".join(Dock.labels(hud.side))
	check(game.voyage_phase == "docked" and work_log and report.contains("完好") and report.contains("无损") and not report.contains("失守") and not report.contains("受损"), "undamaged clear docks automatically, visible work log has no invented damage")
	tap(KEY_ESCAPE)
	tap(KEY_SPACE)
	kill_all()
	tap(KEY_SPACE)
	key(KEY_SPACE, true)
	check(game.voyage_phase == "docked" and not game._wave_active(), "skipping approach lands at station, never into a new battle")
	key(KEY_SPACE, true) # Duplicate non-echo press without release is also suppressed.
	check(game.voyage_phase == "docked" and not game._wave_active(), "duplicate key-down does not launch")
	key(KEY_SPACE, false)
	tap(KEY_SPACE)
	game.get_node("Interceptors").get_child(0).take_trial_damage(99999.0)
	for mount in game._turret_health.keys():
		if mount != "port_0": game.enemy_factory.turret_hit.emit(mount, 99999.0)
	game.enemy_factory.turret_hit.emit("port_0", 99999.0)
	check(game._battle_result.text.contains("左舷 1 号") and game._battle_result.text.contains("第 4 波") and game._battle_result.text.contains("通过 3 段") and game._battle_result.text.contains("击毁 1 架"), "failure receipt reflects last live gun, completed legs and current kills")
	check(game.voyage_phase == "defeat" and game.last_damage_report.is_empty() and not hud.is_visible_in_tree() and game._wave_reward_summary.is_empty(), "defeat has no station, stale report or reward")
	tap(KEY_R)
	check(game._battle_result.text.is_empty() and game.instructions.visible and game.instructions.text.contains("下一座维修站"), "restart clears failure and brings back departure guidance")
	check(game.progression.wave_index == 0 and game.voyage_phase == "cruise" and game.last_damage_report.is_empty() and not hud.is_visible_in_tree(), "restart returns to initial departure")
	print("VOYAGE_ROUNDTRIP failures=", failed)
	quit(failed)
