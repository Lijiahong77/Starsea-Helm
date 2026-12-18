extends SceneTree
var game
var failures := 0
func _initialize() -> void:
	_run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _run() -> void:
	game = load("res://features/gameplay/playable.tscn").instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game.progression.crisis_cleared = 7
	game.progression.wave_index = 7
	check(game.equip_main_variant("starburst"), "controlled wave 8 starburst refit")
	game._start_trial_battle()
	for enemy in game.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(0, 0, 300)
	game._main_control = true
	game._aim_main_gun(0.0, 0.0)
	var muzzle: Node3D = game.main_muzzle
	var origin := muzzle.global_position
	var ray := muzzle.global_basis.y.normalized()
	var guard: Node3D
	for enemy in game.get_node("Interceptors").get_children():
		if enemy.has_method("shield_segment_hit"): guard = enemy; break
	if guard == null:
		check(false, "wave 8 has shielded target")
		quit(1); return
	guard.global_position = origin + ray * 96.0
	var other = game.enemy_factory.spawn_enemy("interceptor", origin + ray * 101.0, game.get_node("Interceptors"))
	other.set_physics_process(false)
	var hp_before: float = other.hp
	var hull_before: float = guard.hp
	var shield_before: float = guard.shield_hp
	var projectile = game._fire_main_gun()
	check(projectile != null and projectile.explosion_radius > 0.0, "equipped starburst launches a physical area round")
	for i in 100: await physics_frame
	check(guard.shield_hp == shield_before - 16.0 and guard.hp == hull_before, "contact starburst damages shield once and no hull")
	check(other.hp == hp_before, "nearby splash target outside max range remains undamaged")
	guard.global_position = origin - ray * 25.0
	var auto = game.get_node("TrialAutoTurrets")
	check(auto._select_target("main") == null, "single in-range rear target outside main arc is rejected")
	game._fire_main_gun()
	var remaining: float = game._manual_cooldowns.main
	for enemy in game.get_node("Interceptors").get_children(): enemy.take_trial_damage(99999.0)
	check(game.progression.crisis_cleared == 8 and game._battle_state == "preparing", "real controlled wave 8 clear")
	check(is_equal_approx(game._manual_cooldowns.main, remaining) and not is_instance_valid(game._alternate_main.shell), "clear cancels pending shell without shortening starburst reload")
	game.queue_free()
	await process_frame
	print("ALTERNATE_MAIN_COMBAT failures=", failures)
	quit(failures)
