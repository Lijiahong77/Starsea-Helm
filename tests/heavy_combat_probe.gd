extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var scene = load("res://features/gameplay/playable.tscn")
	if scene == null:
		print("FAIL scene missing")
		quit(1)
		return
	var game = scene.instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game._equip_model("port", 0, "heavy")
	check(game.loadout.port[0] == "point_defense", "heavy locked before clears")
	for i in range(4):
		game.progression.start_wave()
		game.progression.clear_wave()
	check(game.progression.consume_fresh_unlocks().has({"kind": "variant", "id": "heavy"}), "heavy unlock announcement after four clears")
	game._equip_model("port", 0, "heavy")
	var cfg: Dictionary = game.loadout_bridge.config("port_0")
	check(game.progression.equipped("port") == "heavy" and game.loadout_bridge.slots.port_0.adapter.model_id == "heavy" and game.camera_heavy == Vector2(1.7, 3.0), "real heavy model equipped with baseline camera")
	if cfg.is_empty():
		quit(1)
		return
	game.progression.wave_index = 4
	game._start_trial_battle()
	game._select_sector("port", 0)
	check(is_equal_approx(game._turret_health.port_0, 130.0), "battle applies heavy durability")
	var enemies = game.get_node("Interceptors").get_children()
	for e in enemies:
		e.set_physics_process(false)
		e.hp = 1000.0
		e.global_position = Vector3(500, 500, 500)
	var armored = null
	var other = null
	for e in enemies:
		if e.get_meta("enemy_kind") == "armored": armored = e
		else: other = e
	if armored == null or other == null:
		print("FAIL required enemies missing")
		quit(1)
		return
	# Headless backend cannot capture the mouse; call the manual fire path directly.
	var adapter = game.loadout_bridge.slots.port_0.adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(0)
	var side: Vector3 = pose.direction.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.1: side = Vector3.RIGHT
	armored.global_position = pose.position + pose.direction * 30.0
	other.global_position = armored.global_position + side * 8.0
	game._fire_sub_gun()
	var shots = game.get_node("TrialProjectiles")
	check(shots.get_child_count() == 1 and shots.get_child(0).damage == 40.0 and shots.get_child(0).explosion_radius == 0.0 and shots.get_child(0).armor_multiplier < 0.0, "manual fires one ordinary heavy shot")
	for i in range(15): await physics_frame
	check(is_equal_approx(armored.hp, 1000.0) and is_equal_approx(armored.shield_hp, 20.0) and is_equal_approx(other.hp, 1000.0), "manual heavy drains shield with no splash")
	check(game._hit_notice.text.contains("护盾") and game._hit_notice.text.contains("20"), "manual hit reports shield")
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	armored.hp = 1000.0
	armored.global_position = pose.position + pose.direction * 35.0
	other.global_position = armored.global_position + side * 8.0
	var auto = game.get_node("TrialAutoTurrets")
	var fired: bool = auto._fire_at("port_0", armored)
	check(fired and shots.get_child_count() == 1 and shots.get_child(0).auto_source == "port_0", "auto fires one heavy shot")
	for i in range(18): await physics_frame
	check(is_equal_approx(armored.hp, 992.0) and is_equal_approx(armored.shield_hp, 0.0) and is_equal_approx(other.hp, 1000.0), "auto overflow uses existing armor and no splash")
	check(is_equal_approx(float(cfg.auto_fire_interval), 4.0) and float(cfg.projectile_damage) > 24.0 and float(cfg.hp) > 80.0, "slower stronger and more durable than standard")
	for key in game._turret_health:
		if key != "port_0": game._turret_health[key] = 0.0
	game.trial_auto_enabled = true
	auto.set_physics_process(false)
	armored.hp = 1000.0
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	armored.global_position = pose.position + pose.direction * 30.0
	auto.cooldowns["port_0"] = 4.0
	auto._physics_process(3.9)
	check(shots.get_child_count() == 0, "auto waits during heavy cooldown")
	auto._physics_process(0.11)
	check(shots.get_child_count() == 1 and is_equal_approx(float(auto.cooldowns.port_0), 4.0), "auto fires and resets heavy interval")
	game.queue_free()
	await process_frame
	print("HEAVY failures=", failures)
	quit(failures)
