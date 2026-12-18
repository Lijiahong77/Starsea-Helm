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
	game._equip_model("port", 0, "anti_air")
	check(game.loadout.port[0] == "point_defense", "locked before nine clears")
	for i in range(9):
		game.progression.start_wave()
		game.progression.clear_wave()
	game._equip_model("port", 0, "anti_air")
	var cfg: Dictionary = game.loadout_bridge.config("port_0")
	check(cfg.get("homing", false) and game.progression.equipped("port") == "anti_air" and game.camera_anti_air == Vector2(1.7, 3.0), "anti-air unlocked and equipped with camera baseline")
	if cfg.is_empty(): quit(1); return
	game._start_trial_battle()
	game._select_sector("port", 0)
	# Sector selection only changes the view. Enter takeover like a player so
	# the visible reticle is projected from this mount before checking lock-on.
	var takeover := InputEventMouseButton.new()
	takeover.button_index = MOUSE_BUTTON_RIGHT
	takeover.pressed = true
	if DisplayServer.get_name() == "headless":
		# Dummy display cannot capture the OS mouse; exercise the real follow camera
		# and live reticle, not the unoccupied sector's observation camera.
		game._main_control = true
		game._clamp_sub_aim()
		game._aim_sub_gun()
		game._sub_follow_active = true
		game._aim_sub_gun()
		game._apply_rotation()
	else:
		game._input(takeover)
	check(game._sub_follow_active and game._main_control, "manual takeover active")
	var enemies = game.get_node("Interceptors").get_children()
	for e in enemies:
		e.set_physics_process(false)
		e.hp = 1000.0
		e.global_position = Vector3(800, 800, 800)
	var target = enemies[0]
	var adapter = game.loadout_bridge.slots.port_0.adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(0)
	target.global_position = pose.position + pose.direction * 40.0
	var shot = game._fire_sub_gun()
	check(shot != null and shot.homing_target == target, "manual locks target at real reticle")
	check(game._fire_sub_gun() == null and is_equal_approx(game._manual_cooldowns.port_0, 1.5), "manual cooldown is per mount")
	shot.set_physics_process(false)
	var initial: Vector3 = shot.direction
	var side: Vector3 = initial.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01: side = Vector3.RIGHT
	target.global_position += side * 15.0
	var previous: Vector3 = shot.global_position
	shot._physics_process(0.1)
	check(shot.direction.angle_to(initial) > 0.001 and shot.direction.angle_to(initial) <= deg_to_rad(12.01) and shot.global_position.distance_to(previous) > 9.9, "moving target turns missile at finite rate while flying")
	target.hp = 0.0
	initial = shot.direction
	shot._physics_process(0.1)
	check(shot.direction.is_equal_approx(initial), "dead target keeps last direction")
	shot.queue_free()
	game._manual_cooldowns.port_0 = 0.0
	target.hp = 1000.0
	target.global_position = game.camera.global_position + game.camera.global_basis.z * 20.0
	check(game._manual_missile_target(pose, cfg) == null, "behind-camera target is not acquired")
	target.hp = 0.0
	var straight = game._fire_sub_gun()
	check(straight != null and straight.homing_target == null, "no target fires straight")
	straight.set_physics_process(false)
	initial = straight.direction
	straight._physics_process(0.1)
	check(straight.direction.is_equal_approx(initial), "unlocked missile stays straight")
	straight.queue_free()
	target.hp = 1000.0
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	target.global_position = pose.position + pose.direction * 35.0
	var auto = game.get_node("TrialAutoTurrets")
	var selected = auto._select_target("port_0")
	check(selected == target and auto._fire_at("port_0", selected), "auto selects and fires at real target")
	var missiles = game.get_node("TrialProjectiles").get_children()
	var missile = missiles[missiles.size() - 1]
	check(missile.homing_target == selected and missile.auto_source == "port_0", "auto passes its selected target")
	for i in range(35): await physics_frame
	check(target.hp < 1000.0, "auto missile hits using real segment collision")
	target.hp = 1000.0
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	target.global_position = pose.position + pose.direction * 35.0
	for key in game._turret_health:
		if key != "port_0": game._turret_health[key] = 0.0
	game._main_control = false
	game.trial_auto_enabled = true
	auto.cooldowns["port_0"] = 0.0
	auto._physics_process(0.0)
	check(is_equal_approx(auto.cooldowns.port_0, float(cfg.auto_fire_interval)) and is_equal_approx(float(cfg.auto_fire_interval), 2.5), "automatic firing resets independent configured interval")
	game.trial_auto_enabled = false
	game.queue_free()
	await process_frame
	print("ANTI AIR failures=", failures)
	quit(failures)
