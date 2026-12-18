extends SceneTree
var failures := 0
func check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		failures += 1
func _initialize() -> void:
	_run.call_deferred()
func click(control: Control) -> void:
	var p := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	# The control rectangle is in viewport coordinates, not OS window pixels.
	root.push_input(motion, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game._open_refit()
	await create_timer(0.3).timeout
	await click(game._refit.find_child("Slot_port_0", true, false))
	await click(game._refit.find_child("Remove", true, false))
	check(game.loadout.port[0].is_empty(), "mouse clears starting mount before reinstall")
	await click(game._refit.find_child("Model_point_defense", true, false))
	check(game.loadout.port[0] == "point_defense", "mouse commits selected model")
	check(game.loadout_bridge.config("port_0").size() > 0, "mapped model has trial configuration")
	await click(game._refit.find_child("Model_heavy", true, false))
	check(not game.progression.is_variant_unlocked("heavy") and game._refit.find_child("Model_heavy", true, false).disabled and game._refit.find_child("Model_heavy", true, false).text.contains("本局清完第 4 波"), "mouse request reports heavy unlock gate")
	check(game.loadout.port[0] == "point_defense" and game.progression.equipped("port") == "flak" and game.loadout_bridge.slots.port_0.adapter.model_id == "point_defense" and game.loadout_bridge.config("port_0") == game.progression.variant_info("flak"), "locked heavy neither replaces nor supplies stats to installed flak")
	await click(game._refit.find_child("Remove", true, false))
	check(game.loadout.port[0] == "" and not game._turret_health.has("port_0"), "mouse removes slot")
	await click(game._refit.find_child("Back", true, false))
	check(not game._refit.visible and not game._ui_mode, "mouse closes refit")
	game.queue_free()
	await process_frame
	print("NEW_FULL_REFIT failures=", failures)
	quit(failures)
