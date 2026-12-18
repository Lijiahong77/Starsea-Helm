extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game.progression.crisis_cleared = 4
	game._equip_model("port", 0, "heavy")
	game._start_trial_battle()
	game._remove_enemies()
	game._select_sector("port", 0)
	var parent = game.get_node("Interceptors")
	var adapter = game.loadout_bridge.slots.port_0.adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(0)
	var enemy = game.enemy_factory.spawn_enemy("armored", pose.position + pose.direction * 35.0, parent)
	var other = game.enemy_factory.spawn_enemy("armored", Vector3(900, 900, 900), parent)
	var ordinary = game.enemy_factory.spawn_enemy("bomber", Vector3(950, 900, 900), parent)
	if enemy == null or other == null or ordinary == null:
		print("FAIL required factory enemies")
		quit(1)
		return
	for e in [enemy, other, ordinary]: e.set_physics_process(false)
	check(is_equal_approx(enemy.shield_hp, 60.0) and is_equal_approx(other.shield_hp, 60.0) and enemy.shield_visual.visible, "independent armored instances spawn shield")
	var hp: float = enemy.hp
	var shot = game._fire_sub_gun()
	check(shot != null, "real manual heavy fired")
	if shot != null:
		shot.set_physics_process(false)
		var manual_start: Vector3 = shot.global_position
		var manual_end: Vector3 = manual_start + shot.direction * shot.speed * 0.3
		var manual_t: float = enemy.shield_segment_hit(manual_start, manual_end)
		shot._physics_process(0.3)
		check(manual_t >= 0.0 and shot.global_position.distance_to(manual_start.lerp(manual_end, manual_t)) < 0.01, "manual shot stops on shield")
	check(is_equal_approx(enemy.hp, hp) and is_equal_approx(enemy.shield_hp, 20.0) and enemy.hit_reaction.active, "manual hit absorbs 40 and keeps hit reaction")
	check(is_equal_approx(other.shield_hp, 60.0), "other instance unchanged")
	var auto = game.get_node("TrialAutoTurrets")
	var fired: bool = auto._fire_at("port_0", enemy)
	check(fired, "real automatic heavy fired")
	if fired:
		var auto_shot = game.get_node("TrialProjectiles").get_children().back()
		auto_shot.set_physics_process(false)
		var auto_start: Vector3 = auto_shot.global_position
		var auto_end: Vector3 = auto_start + auto_shot.direction * auto_shot.speed * 0.3
		var auto_t: float = enemy.shield_segment_hit(auto_start, auto_end)
		auto_shot._physics_process(0.3)
		check(auto_t >= 0.0 and auto_shot.global_position.distance_to(auto_start.lerp(auto_end, auto_t)) < 0.01, "automatic shot stops on shield")
	check(is_equal_approx(enemy.shield_hp, 0.0) and is_equal_approx(enemy.hp, hp - 8.0), "auto overflow 20 through 0.4 armor")
	await create_timer(0.4).timeout
	check(not is_instance_valid(enemy.shield_visual), "break feedback finishes and shield visual disappears")
	enemy.target_provider = Callable()
	enemy._physics_process(60.0)
	check(is_equal_approx(enemy.shield_hp, 0.0) and not is_instance_valid(enemy.shield_visual), "shield does not regenerate after 60 simulated seconds")
	enemy.take_trial_damage(10.0)
	check(is_equal_approx(enemy.shield_hp, 0.0) and is_equal_approx(enemy.hp, hp - 12.0), "broken shield stays off; later hit uses armor")
	ordinary.take_trial_damage(10.0)
	check(is_equal_approx(ordinary.hp, ordinary.max_hp - 10.0), "non-armored damage unchanged")
	var miss = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(miss)
	miss.set_physics_process(false)
	miss.global_position = other.global_position + Vector3(40, 0, 0)
	miss.direction = Vector3.FORWARD
	miss._physics_process(1.0)
	check(is_equal_approx(other.shield_hp, 60.0), "real projectile miss leaves shield unchanged")
	var aoe = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(aoe)
	aoe.set_physics_process(false)
	aoe.global_position = other.global_position + Vector3(0, 0, 15)
	aoe.direction = Vector3.FORWARD
	aoe.speed = 100.0
	aoe.damage = 18.0
	aoe.explosion_radius = 6.0
	var shield_t: float = other.shield_segment_hit(aoe.global_position, aoe.global_position + Vector3.FORWARD * 30.0)
	var shield_entry: Vector3 = aoe.global_position + Vector3.FORWARD * 30.0 * shield_t
	# Keep the splash candidate near the new surface impact without its large
	# legacy spherical hit volume blocking the direct shot first.
	ordinary.hit_radius = 0.1
	ordinary.global_position = shield_entry + Vector3(4, 0, 0)
	aoe._physics_process(0.3)
	var explosion = game.get_node_or_null("AreaExplosion")
	check(shield_t >= 0.0 and aoe.global_position.distance_to(shield_entry) < 0.01 and explosion != null and explosion.global_position.distance_to(shield_entry) < 0.01, "area explosion centered on shield contact")
	check(is_equal_approx(other.shield_hp, 42.0) and is_equal_approx(other.hp, other.max_hp) and ordinary.hp < ordinary.max_hp - 10.0, "area direct shield and nearby unarmored damage")
	var missile = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(missile)
	missile.set_physics_process(false)
	missile.global_position = other.global_position + Vector3(0, 0, 15)
	missile.direction = Vector3.FORWARD
	missile.homing_target = other
	missile.homing_turn_degrees_per_second = 90.0
	missile.damage = 10.0
	missile.interference_duration = 2.0
	missile.interference_movement_multiplier = 0.65
	missile.interference_attack_multiplier = 0.5
	missile._physics_process(0.3)
	check(absf(other.shield_visual.to_local(missile.global_position).length() - other.shield_visual.mesh.radius) < 0.01, "homing shot stops on shield surface")
	check(is_equal_approx(other.shield_hp, 32.0) and other.interference.remaining > 0.0, "homing projectile and interference affect shielded target")
	enemy.take_trial_damage(10000.0)
	check(enemy.is_queued_for_deletion(), "armored enemy destroyed after shield broken")
	game.queue_free()
	await process_frame
	print("SHIELD_INTEGRATED failures=", failures)
	quit(failures)
