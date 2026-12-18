extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game._start_trial_battle()
	game._select_sector("port", 0)
	check(game._fire_sub_gun() != null, "first shot")
	check(game._fire_sub_gun() == null, "same mount rejects immediate repeat")
	game._select_sector("starboard", 0)
	check(game._fire_sub_gun() != null, "another mount fires independently")
	game._select_sector("port", 0)
	check(game._fire_sub_gun() == null, "switching back cannot bypass")
	check(game._fire_main_gun() != null and game._fire_main_gun() == null, "main also rejects immediate repeat")
	game._turret_health["main"] = 0.0
	check(game._fire_main_gun() == null, "destroyed main cannot fire directly")
	game._turret_health["main"] = game.trial_main_hp
	game._battle_state = "preparing"
	check(game._fire_sub_gun() == null, "preparation blocks direct fire")
	game._battle_state = "active"
	check(game._fire_sub_gun() == null, "battle transitions do not erase cooldown")
	check(not game.loadout_bridge.install("port", 0, "anti_armor", "anti_armor"), "retired anti-armor has no playable mapping")
	check(not game.loadout_bridge.install("port", 0, "lance", "lance"), "old lance gameplay is not the interference weapon")
	var pairs := {"point_defense": "flak", "rapid": "gatling", "heavy": "heavy", "spread": "spread", "area": "area", "anti_air": "anti_air", "lance": "interference"}
	for model in pairs:
		check(game.loadout_bridge.install("port", 0, model, pairs[model]), model + " install")
		game._manual_cooldowns["port_0"] = 0.0
		var cfg: Dictionary = game.loadout_bridge.config("port_0")
		check(float(cfg.get("manual_fire_interval", 0.0)) > 0.0 and game._fire_sub_gun() != null and game._fire_sub_gun() == null, model + " fires once then cools down")
		check(is_equal_approx(float(game._manual_cooldowns["port_0"]), float(cfg.manual_fire_interval)), model + " uses configured interval")
	game.loadout_bridge.install("port", 0, "rapid", "gatling")
	check(game._fire_sub_gun() == null, "refitting a mount does not reset its cooldown")
	game._manual_cooldowns["port_0"] = 0.0
	check(game._fire_sub_gun() != null, "rapid fires before timed wait")
	await create_timer(0.7).timeout
	check(game._fire_sub_gun() != null, "cooldown expires with elapsed game time")
	game._restart_playable()
	check(game._manual_cooldowns.is_empty(), "restart resets cooldowns")
	game.queue_free()
	await process_frame
	print("MANUAL COOLDOWN failures=", failures)
	quit(failures)
