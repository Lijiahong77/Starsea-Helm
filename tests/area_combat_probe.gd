extends SceneTree
var fails := 0
var cleared_signals := 0
func check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok: fails += 1
func _initialize() -> void:
	run.call_deferred()
func on_cleared(_index: int) -> void:
	cleared_signals += 1
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game._equip_model("port", 0, "area")
	check(game.loadout.port[0] == "point_defense", "locked area cannot be equipped")
	for i in range(7):
		game.progression.start_wave()
		game.progression.clear_wave()
	game._equip_model("port", 0, "area")
	var cfg: Dictionary = game.loadout_bridge.config("port_0")
	check(game.progression.equipped("port") == "area" and not cfg.is_empty() and game.camera_area == Vector2(1.7, 3.0), "area unlocked, equipped and camera baseline")
	if cfg.is_empty():
		quit(1)
		return
	game.progression.wave_index = 4
	game.playable_wave_cleared.connect(on_cleared)
	game._start_trial_battle()
	game._select_sector("port", 0)
	var enemies = game.get_node("Interceptors").get_children()
	for e in enemies:
		e.set_physics_process(false)
		e.hp = 1000.0
		e.global_position = Vector3(500, 500, 500)
	var target = enemies[0]
	var inside = null
	for e in enemies:
		if e.get_meta("enemy_kind") == "armored": inside = e
	check(inside != null, "cluster includes real armored enemy")
	if inside == null:
		quit(1)
		return
	var outside = enemies[1] if enemies[1] != inside else enemies[2]
	var adapter = game.loadout_bridge.slots.port_0.adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(0)
	var side: Vector3 = pose.direction.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.1: side = Vector3.RIGHT
	target.global_position = pose.position + pose.direction * 30.0
	inside.global_position = target.global_position + side * 5.0
	outside.global_position = target.global_position + side * 20.0
	var shot = game._fire_sub_gun()
	check(shot != null and game.get_node("TrialProjectiles").get_child_count() == 1, "manual fires one area projectile")
	var saw_explosion := false
	for i in range(14):
		await physics_frame
		if game.find_child("AreaExplosion", false, false) != null: saw_explosion = true
	check(is_equal_approx(target.hp, 982.0) and is_equal_approx(inside.hp, 1000.0) and is_equal_approx(inside.shield_hp, 42.0) and is_equal_approx(outside.hp, 1000.0), "manual direct once, armored shield absorbs splash, outside untouched")
	check(saw_explosion, "brief impact feedback created")
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	target.hp = 1000.0
	inside.hp = 1000.0
	target.global_position = pose.position + pose.direction * 35.0
	inside.global_position = target.global_position + side * 5.0
	outside.global_position = target.global_position + side * 20.0
	var auto = game.get_node("TrialAutoTurrets")
	var fired: bool = auto._fire_at("port_0", target)
	check(fired and game.get_node("TrialProjectiles").get_child_count() == 1, "auto fires same single projectile")
	for i in range(18): await physics_frame
	check(is_equal_approx(target.hp, 982.0) and is_equal_approx(inside.hp, 1000.0) and is_equal_approx(inside.shield_hp, 24.0) and is_equal_approx(outside.hp, 1000.0), "auto direct once, armored shield absorbs splash, outside untouched")
	for child in game.get_children():
		if child.name == "AreaExplosion": child.queue_free()
	await process_frame
	var miss_cfg: Dictionary = cfg.duplicate()
	miss_cfg.projectile_max_lifetime = 0.05
	game._spawn_variant_shots({"position": Vector3(800, 800, 800), "direction": Vector3.FORWARD}, miss_cfg, "")
	for i in range(8): await physics_frame
	check(game.find_child("AreaExplosion", false, false) == null and is_equal_approx(outside.hp, 1000.0), "miss expiry causes no explosion or damage")
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	# Break the remaining shield through the real damage API before the cluster-kill check.
	inside.take_trial_damage(inside.shield_hp)
	check(game._hit_notice.text.contains("击破重甲护盾"), "break reports shield destruction")
	for e in enemies:
		e.hp = 1.0
		e.global_position = pose.position + pose.direction * 30.0 + side * 2.0
	var before: int = game.progression.cleared_total
	# Manual cooldown was added after this probe; wait rather than bypass it.
	await create_timer(float(cfg.manual_fire_interval) + 0.1).timeout
	check(game._fire_sub_gun() != null, "cluster shot fires after manual cooldown")
	for i in range(14): await physics_frame
	check(game._battle_state == "preparing" and game.progression.cleared_total == before + 1 and cleared_signals == 1, "cluster kill clears wave exactly once")
	game.queue_free()
	await process_frame
	print("AREA failures=", fails)
	quit(fails)
