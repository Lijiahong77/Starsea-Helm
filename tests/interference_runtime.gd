extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func target(_position: Vector3, _key: String) -> Dictionary:
	return {"key": "main", "position": Vector3(0, 3, -500)}
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	var p = game.progression
	check(not p.is_variant_unlocked("interference"), "locked initially")
	p.crisis_cleared = 6
	game._refit.equip_requested.emit("port", 0, "interference")
	check(game.loadout.port[0] == "interference" and p.equipped("port") == "interference" and game.loadout_bridge.slots.port_0.adapter.model_id == "lance", "real refit equips distinct gameplay with lance art")
	game._equip_model("port", 0, "anti_armor")
	game._equip_model("port", 0, "lance")
	check(game.loadout.port[0] == "interference" and not p.is_variant_unlocked("lance") and not p.is_variant_unlocked("anti_armor"), "old weapons unavailable")
	game._start_trial_battle()
	game._remove_enemies()
	game._select_sector("port", 0)
	var auto = game.get_node("TrialAutoTurrets")
	for kind in ["interceptor", "bomber", "armored"]:
		for mode in ["manual", "auto"]:
			var adapter = game.loadout_bridge.slots.port_0.adapter
			adapter.sync_joints()
			var pose: Dictionary = adapter.muzzle_pose(0)
			var enemy = game.enemy_factory.spawn_enemy(kind, pose.position + pose.direction * 35.0, game.get_node("Interceptors"))
			enemy.set_physics_process(false)
			enemy.target_provider = target
			game._manual_cooldowns["port_0"] = 0.0
			var shot: Node3D
			if mode == "manual":
				shot = game._fire_sub_gun()
				check(shot != null and game._fire_sub_gun() == null, kind + " manual per-mount cooldown")
			else:
				var ok: bool = auto._fire_at("port_0", enemy)
				check(ok, kind + " automatic fires")
				if ok: shot = game.get_node("TrialProjectiles").get_children().back()
			if shot != null:
				shot.set_physics_process(false)
				shot._physics_process(0.3)
			var damage_seen: bool = enemy.shield_hp < enemy.shield_max if kind == "armored" else enemy.hp < enemy.max_hp
			check(enemy.interference.remaining > 0.0 and damage_seen and enemy.hit_reaction.active, kind + " " + mode + " projectile hits and applies")
			# Isolate interference timing from the separately tested hit response.
			enemy.hit_reaction.tick(10.0)
			if kind == "interceptor":
				enemy.phase = "burst"
				enemy._phase_time = 99.0
				enemy._attack_timer = 1.0
				enemy._heading = Vector3.FORWARD
			else:
				enemy._timer = 1.0
			var before: Vector3 = enemy.global_position
			enemy._physics_process(0.1)
			var distance: float = before.distance_to(enemy.global_position)
			var timer: float = enemy._attack_timer if kind == "interceptor" else enemy._timer
			check(is_equal_approx(distance, enemy.speed * 0.65 * 0.1) and is_equal_approx(timer, 0.95), kind + " " + mode + " measured movement and attack timing slowed")
			enemy.apply_interference(4.0, 0.65, 0.5)
			check(is_equal_approx(enemy.interference.movement, 0.65), kind + " refresh does not compound")
			enemy.interference.tick(4.0)
			check(enemy.interference.movement == 1.0 and enemy.interference.attack == 1.0, kind + " expires and restores")
			if kind == "interceptor":
				enemy._attack_timer = 1.0
			else:
				enemy._timer = 1.0
			before = enemy.global_position
			enemy._physics_process(0.1)
			distance = before.distance_to(enemy.global_position)
			timer = enemy._attack_timer if kind == "interceptor" else enemy._timer
			check(is_equal_approx(distance, enemy.speed * 0.1) and is_equal_approx(timer, 0.9), kind + " " + mode + " movement and attack recover")
			enemy.queue_free()
			await process_frame
	var pose: Dictionary = game.loadout_bridge.prepare_fire("port_0", 0, 80, true)
	var enemy = game.enemy_factory.spawn_enemy("interceptor", pose.position + pose.direction * 35.0 + Vector3.UP * 20.0, game.get_node("Interceptors"))
	enemy.set_physics_process(false)
	game._manual_cooldowns["port_0"] = 0.0
	var miss = game._fire_sub_gun()
	miss.set_physics_process(false)
	miss._physics_process(2.0)
	check(enemy.interference.remaining == 0.0 and enemy.hp == enemy.max_hp, "miss expires without interference or damage")
	enemy.queue_free()
	game._restart_playable()
	check(game._manual_cooldowns.is_empty() and game.get_node("Interceptors").get_child_count() == 0, "restart clears transient state")
	game.queue_free()
	await process_frame
	print("INTERFERENCE failures=", failures)
	quit(failures)
