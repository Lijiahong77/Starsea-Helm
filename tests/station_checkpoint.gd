extends SceneTree
const Dock := preload("res://tests/voyage_arrival.gd")
## Run via run_station_checkpoint.py; it provisions only project-local isolated test slots.
var g
var failed := 0
var starts := []
var clears := []
var path := ""
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1
func tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code; e.pressed = down
		root.push_input(e, true)
func disk() -> Dictionary: return g.checkpoint.read_station()
func choose(slot: String, option: String) -> bool:
	tap(KEY_B)
	return Dock.press(g.dock_console, "Slot_" + slot) and Dock.press(g.dock_console, "Option_" + option)
func saved_text() -> String:
	var saved: Label = g.dock_console.saved
	return saved.text if is_instance_valid(saved) and saved.is_visible_in_tree() else ""
func clear_live_wave() -> void:
	for enemy in g.get_node("Interceptors").get_children(): enemy.take_trial_damage(999999.0)
func observable() -> String:
	var wave: Dictionary = g.preview_next_wave()
	var hud = g.dock_console
	var title := Dock.labels(hud.header)
	var berth := Dock.labels(hud.side)
	check(Dock.press(hud, "WorkLog"), "visible work log opens")
	var work_log := Dock.labels(hud.side)
	check("\n".join(work_log).contains("上站改装回执") and "\n".join(work_log).contains("受损"), "work log actually shows previous change and damage")
	tap(KEY_ESCAPE)
	return JSON.stringify([title, berth, work_log, g.last_damage_report, g._turret_health, g.loadout,
		g.progression.main_variant, str(g.tactical.run_seed), str(g.tactical._rng.state), g.tactical._last_id,
		wave.tactical.id, str(wave.tactical.next_rng_state), wave.total], "", true, true)
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")); await scene_changed; await process_frame
	g = current_scene
	if not g.has_method("_save_berth"): check(false, "checkpoint hooks absent"); quit(1); return
	var args := OS.get_cmdline_user_args()
	var mode := args[-1]
	if mode == "isolated":
		check(g.checkpoint.path.is_empty(), "ordinary headless current scene never uses the real slot")
		quit(failed); return
	path = g.checkpoint.path
	if path.is_empty() or not path.replace("\\", "/").contains("/.godot/station-checkpoint-tests/"):
		check(false, "test slot isolation"); quit(1); return
	g.playable_wave_started.connect(func(_n, wave): starts.append(wave.duplicate(true)))
	g.playable_wave_cleared.connect(func(n): clears.append(n))
	g.trial_auto_enabled = false
	check(g._opening_berth() and g.progression.wave_index == 0, "fresh process opens departure, never auto-restores")
	if mode == "create":
		check(not FileAccess.file_exists(path) and not g.instructions.text.contains("F9"), "empty slot: no false continue prompt")
		g.tactical.begin_run(-8490631947321431057)
		for n in range(1, 9):
			tap(KEY_SPACE)
			if not g._wave_active(): check(false, "no live wave"); quit(1); return
			if n == 8: g.enemy_factory.turret_hit.emit("dorsal_0", 20.0)
			clear_live_wave()
			if n == 1: check(not FileAccess.file_exists(path), "no save at clear")
			tap(KEY_SPACE)
			if n == 1: check(g.voyage_phase == "approach" and not FileAccess.file_exists(path), "no save during approach")
			if n == 1:
				for tick in 5000:
					if g.voyage_phase == "docked": break
					await process_frame
			else: tap(KEY_SPACE)
			if g.voyage_phase != "docked" or not g.dock_console.is_visible_in_tree() or disk().get("stop") != n:
				check(false, "missing dock autosave " + str(n)); quit(1); return
			if n == 7:
				check(choose("port_0", "rapid") and await Dock.install(g.dock_console) and g.loadout.port[0] == "rapid", "confirmed stop-seven change for the next receipt")
				tap(KEY_ESCAPE)
		check(clears.size() == 8 and disk().main == "standard", "eight docked checkpoints via real clears, standard still fitted")
		var primary := FileAccess.get_sha256(path)
		check(choose("port_1", "interference") and g.loadout.port[1] == "" and FileAccess.get_sha256(path) == primary, "selecting preview does not equip or write")
		check(await Dock.install(g.dock_console), "confirmed secondary installation finishes")
		check(disk().slots.port2 == "interference", "confirmed secondary fitting persisted before leaving menu")
		check(choose("starboard_0", "empty") and await Dock.install(g.dock_console), "confirmed removal finishes")
		check(disk().slots.starboard == "", "deliberately empty socket persisted")
		check(choose("main", "starburst") and await Dock.install(g.dock_console), "confirmed main installation finishes")
		check(disk().main == "starburst", "confirmed main fitting persisted before leaving menu")
		tap(KEY_ESCAPE)
		var oracle := FileAccess.open(path + ".oracle", FileAccess.WRITE)
		oracle.store_string(observable()); oracle.close()
		if failed: quit(failed); return
		print("REQUEST_SAVE_EXIT")
		tap(KEY_F8)
		await process_frame; await process_frame
		check(false, "F8 did not exit after save")
	elif mode == "bench":
		var before := FileAccess.get_sha256(path)
		tap(KEY_F2); await scene_changed; await process_frame
		check(current_scene.scene_file_path.ends_with("test_bench.tscn") and current_scene.menu.visible, "F2 entered separate test bench")
		current_scene.start_from_form(); await process_frame; await process_frame
		check(is_instance_valid(current_scene.arena) and current_scene.arena.checkpoint.path.is_empty(), "live bench arena has no checkpoint path")
		tap(KEY_F9); tap(KEY_F8)
		check(FileAccess.get_sha256(path) == before, "F2 cannot overwrite player progress")
	elif mode == "bad":
		var before := FileAccess.get_sha256(path)
		tap(KEY_F9)
		check(g._opening_berth() and g.instructions.text.contains("原文件已保留") and FileAccess.get_sha256(path) == before, "unusable files: no state change, clear error and original intact")
		tap(KEY_SPACE); clear_live_wave(); tap(KEY_SPACE); tap(KEY_SPACE); tap(KEY_F8)
		await process_frame; await process_frame
		check(g.voyage_phase == "docked" and saved_text().contains("未保存") and FileAccess.get_sha256(path) == before, "corrupt slot not silently overwritten on next dock or quit")
	else:
		check(g.instructions.text.contains("F9"), "explicit continue offered at departure")
		var before := FileAccess.get_sha256(path)
		tap(KEY_F9)
		if g.voyage_phase != "docked" or not g.dock_console.is_visible_in_tree(): check(false, "could not restore visible dock"); quit(1); return
		check(observable() == FileAccess.get_file_as_string(path + ".oracle"), "same stop, receipt, seven-mount report, models, HP, forecast and 64-bit RNG/history")
		check(g.loadout_bridge.slots.port_1.adapter.model_id == "lance" and g.loadout_bridge.slots.port_1.variant == "interference" and g.loadout_bridge.slots.starboard_0.variant == "", "physical model bindings and empty socket restored")
		check(clears.is_empty() and starts.is_empty() and g.progression.consume_fresh_unlocks().is_empty() and g.progression.cleared_total == 8, "no clear, reward or spawn reissued")
		check(FileAccess.get_sha256(path) == before, "continuing is read-only")
		if mode == "backup":
			check(saved_text().contains("备份"), "corrupt primary clearly falls back to intact backup")
		elif mode == "failwrite":
			check(choose("port_0", "point_defense") and await Dock.install(g.dock_console), "fitting finishes even when persistence fails")
			tap(KEY_ESCAPE)
			check(saved_text().contains("保存失败"), "refit write failure visible on the berth")
			tap(KEY_F8); await process_frame; await process_frame
			check(g.voyage_phase == "docked" and saved_text().contains("未退出") and FileAccess.get_sha256(path) == before, "failed save-and-exit remains playable and old primary unchanged")
			check(DirAccess.remove_absolute(path + ".tmp") == OK, "released isolated simulated obstruction")
			if failed: quit(failed); return
			print("RETRY_SAVE_EXIT")
			tap(KEY_F8); await process_frame; await process_frame
			check(false, "retry did not exit after obstruction removed")
		else:
			var expected: Dictionary = g.preview_next_wave()
			tap(KEY_F9); tap(KEY_SPACE)
			check(starts.size() == 1 and starts[0] == expected and g.progression.wave_index == 9 and g.tactical._rng.state == expected.tactical.next_rng_state, "next launch consumes exactly the forecast once")
			clear_live_wave(); tap(KEY_SPACE); tap(KEY_SPACE)
			check(clears == [9] and g.progression.cleared_total == 9 and disk().get("stop") == 9, "next clear awards once and replaces checkpoint at next dock")
	print("STATION_CHECKPOINT ", mode, " failures=", failed)
	quit(failed)
