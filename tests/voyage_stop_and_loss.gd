extends SceneTree
## Real configured entry and keyboard flow. Damage/clears are controlled, not a balance test.
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func tap(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func arrive(stop: int, callsign: String) -> void:
	tap(KEY_SPACE)
	for enemy in game.get_node("Interceptors").get_children():
		if not enemy.is_queued_for_deletion(): enemy.take_trial_damage(99999.0)
	tap(KEY_SPACE)
	check(game.voyage_phase == "approach" and game.instructions.visible and game.instructions.text.contains(callsign), "approach identifies " + callsign)
	tap(KEY_SPACE)
	var dock=game.dock_console
	var helper=preload("res://tests/voyage_arrival.gd")
	var title: String = " ".join(helper.labels(dock.header))
	check(game.voyage_phase == "docked" and dock.is_visible_in_tree() and title.contains("%02d" % stop) and title.contains(callsign), "docked title: " + title)
	tap(KEY_B)
	tap(KEY_ESCAPE)
	check(dock.is_visible_in_tree() and dock.page=="berth" and " ".join(helper.labels(dock.header)) == title, "return from fitting keeps this callsign")

func lose(order: Array, names: Array) -> void:
	tap(KEY_SPACE)
	if not game._wave_active():
		check(false, "prerequisite: active battle")
		return
	game.enemy_factory.turret_hit.emit("port_1", 9999.0) # Empty socket is not a loss.
	game.enemy_factory.turret_hit.emit(order[-1], 1.0) # Damaged, not disabled yet.
	for key in order:
		game.enemy_factory.turret_hit.emit(key, 9999.0)
		game.enemy_factory.turret_hit.emit(key, 9999.0) # A repeated impact is not a second loss.
	var text: String = game._battle_result.text
	print("RESULT ", text.replace("\n", " / "))
	check(game.voyage_phase == "defeat" and game._battle_result.is_visible_in_tree() and not game.voyage_panel.visible and text.contains("货运航程中断"), "failure is not a docking")
	var last := -1
	for mount: String in names:
		var at := text.find(mount)
		check(at > last and text.count(mount) == 1, "single chronological record: " + mount)
		last = at
	check(not text.contains("2 号") and not text.contains("拦截机") and not text.contains("轰炸机") and game._hit_notice.text.is_empty(), "no uninstalled mount, guessed attacker or duplicate hit notice")
	check(text.count("第 ") == 1 and not text.contains("失守，货船"), "recap lists the whole sequence, not a single last mount")

func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1); return
	await scene_changed
	game = current_scene
	if not game.has_method("_uses_voyage") or not game._uses_voyage(): quit(1); return
	check(game.instructions.text.contains("引潮"), "departure names the first destination")
	arrive(1, "引潮")
	await process_frame
	arrive(2, "铜铃")
	await process_frame
	lose(["starboard_0", "main", "dorsal_0", "port_0"], ["右舷 1 号", "主炮", "顶部 1 号", "左舷 1 号"])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/voyage-loss-recap.png") == OK, "captured actual failure receipt")
	check(game._battle_result.text.contains("第 3 波") and game._battle_result.text.contains("已通过 2 段"), "retains actual segment and wave counts")
	tap(KEY_R)
	check(game._battle_result.text.is_empty() and game._disabled_order.is_empty() and not game.voyage_panel.visible and game.instructions.text.contains("引潮"), "R clears the recap immediately and restores the first destination")
	await process_frame
	arrive(1, "引潮")
	check(game._battle_result.text.is_empty(), "next normal stop has no old loss recap")
	await process_frame
	lose(["port_0", "dorsal_0", "starboard_0", "main"], ["左舷 1 号", "顶部 1 号", "右舷 1 号", "主炮"])
	tap(KEY_R)
	# Formatting stress: a fully fitted seven-mount ship, reached here without
	# walking a whole refit so the recap wrap is proven at its widest case.
	tap(KEY_SPACE)
	var empty := ["port_1", "starboard_1", "dorsal_1"]
	for key: String in empty:
		game._starting_mounts[key].model = "rapid"
		game._turret_health[key] = 60.0
	var seven := ["main", "port_0", "port_1", "starboard_0", "starboard_1", "dorsal_0", "dorsal_1"]
	var seven_names := ["主炮", "左舷 1 号", "左舷 2 号", "右舷 1 号", "右舷 2 号", "顶部 1 号", "顶部 2 号"]
	for key: String in seven: game.enemy_factory.turret_hit.emit(key, 9999.0)
	var wide: String = game._battle_result.text
	print("SEVEN ", wide.replace("\n", " / "))
	var seen := -1
	var ok := true
	for name_: String in seven_names:
		var at := wide.find(name_)
		ok = ok and at > seen and wide.count(name_) == 1
		seen = at
	check(ok and wide.count("→") == 6, "seven-mount recap keeps every name once, in order")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/voyage-loss-seven.png") == OK, "captured widest failure receipt")
	tap(KEY_R)
	game.queue_free()
	await process_frame
	await process_frame
	print("VOYAGE_STOP_AND_LOSS failures=", failures)
	quit(failures)
