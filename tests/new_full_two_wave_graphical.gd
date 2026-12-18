extends SceneTree
var failures := 0
var shots := 0
var hits := 0
func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	if not value:
		failures += 1
func on_shot(_shot: Node3D, _enemy: Node3D) -> void:
	shots += 1
func on_hit(_key: String, _amount: float) -> void:
	hits += 1
func click(button: Control) -> void:
	var p := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		Input.parse_input_event(e)
		await process_frame
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var packed := load("res://features/gameplay/playable.tscn") as PackedScene
	if packed == null:
		printerr("scene missing")
		quit(1)
		return
	var game = packed.instantiate()
	if not game.has_method("_restart_playable"):
		printerr("playable script failed to load")
		quit(1)
		return
	game.trial_main_hp = 10000.0
	game.trial_sub_hp = 10000.0
	game.trial_auto_enabled = false
	root.add_child(game)
	await physics_frame
	check(game.enemy_factory != null and game._battle_state == "preparing" and game.get_node("Interceptors").get_child_count() == 0, "preparation no wave")
	game.enemy_factory.projectile_spawned.connect(on_shot)
	game.enemy_factory.turret_hit.connect(on_hit)
	game._open_refit()
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	game._input(space)
	check(game._battle_state == "preparing" and not game.progression.active, "refit blocks start input")
	game._refit.close_refit()
	for round in range(1, 3):
		var previous_shots := shots
		var previous_hits := hits
		game._start_trial_battle()
		await physics_frame
		check(game._wave_index == round and game._alive.size() == round + 3, "composition wave %d" % round)
		if round == 2:
			check(game.loadout.port[0] == "point_defense" and not game.progression.is_variant_unlocked("gatling"), "no replacement before second clear")
		for frame in range(2200):
			await physics_frame
			if shots > previous_shots and hits > previous_hits:
				break
		check(shots > previous_shots, "natural enemy shoots wave %d" % round)
		check(hits > previous_hits, "natural projectile damages turret wave %d" % round)
		# Hold an actual factory shot in flight immediately across the result transition.
		var attacker = game.get_node("Interceptors").get_child(0)
		attacker.set_physics_process(false)
		var target: Dictionary = game._find_trial_target(attacker.global_position, "")
		attacker._target_key = target.key
		attacker.get_node("Interceptor").look_at(target.position, Vector3.UP, true)
		var count_before := shots
		attacker.attack_requested.emit(attacker)
		var old_shot = game.enemy_factory.get_child(game.enemy_factory.get_child_count() - 1) if shots > count_before else null
		check(old_shot != null, "in-flight shot set up wave %d" % round)
		# Forced kills isolate wave accounting, not natural balance.
		for enemy in game.get_node("Interceptors").get_children():
			enemy.take_trial_damage(99999.0)
		check(old_shot != null and old_shot.is_queued_for_deletion() and not old_shot.is_physics_processing(), "in-flight shot disabled on clear %d" % round)
		await physics_frame
		check(game._battle_state == "preparing" and game.progression.cleared_total == round and game._alive.is_empty(), "forced clear exactly once wave %d" % round)
		var health: Dictionary = game._turret_health.duplicate()
		for frame in range(30):
			await physics_frame
		check(game._turret_health == health and game.get_node("Interceptors").get_child_count() == 0, "no stale shots or autostart wave %d" % round)
		check(await preload("res://tests/voyage_arrival.gd").wait_for_dock(game), "automatic arrival before fitting/launch")
		if round == 2:
			game._open_refit()
			await create_timer(0.2).timeout
			await click(game._refit.find_child("Slot_port_0", true, false))
			await click(game._refit.find_child("Model_rapid", true, false))
			check(game.loadout.port[0] == "rapid" and game.progression.equipped("port") == "gatling", "graphical mouse changes model after wave two")
			await click(game._refit.find_child("Back", true, false))
			check(not game._refit.visible, "mouse closes wave refit")
	game._start_trial_battle()
	await physics_frame
	check(game.loadout_bridge.slots.port_0.adapter.model_id == "rapid", "installed model persists into wave three")
	var before: int = game.progression.cleared_total
	check(game.progression.equip("port", "gatling") == false, "progression locked during combat")
	for key in game._turret_health.keys():
		game._apply_enemy_damage(key, 99999.0)
	check(game._battle_state == "defeat" and not game.progression.active and game.progression.cleared_total == before, "defeat no clear credit")
	var ev := InputEventKey.new()
	ev.keycode = KEY_R
	ev.pressed = true
	game._input(ev)
	check(game._battle_state == "preparing" and game.progression.wave_index == 0 and game.progression.cleared_total == before, "restart preserves cumulative statistic")
	check(not game.progression.is_variant_unlocked("gatling") and game.progression.equipped("port") == "flak" and game.loadout.port[0] == "point_defense" and game.loadout_bridge.slots.port_0.adapter.model_id == "point_defense", "restart removes unearned rapid from loadout and physical model")
	game.queue_free()
	await process_frame
	print("RESULT failures=", failures, " natural_shots=", shots, " natural_hits=", hits)
	quit(failures)