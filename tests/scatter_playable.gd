extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game._equip_model("port", 0, "spread")
	check(game.loadout.port[0] == "point_defense", "locked scatter cannot replace initial turret")
	for i in range(11):
		game.progression.start_wave()
		game.progression.clear_wave()
	game._equip_model("port", 0, "spread")
	check(game.loadout.port[0] == "point_defense" and not game.progression.is_variant_unlocked("spread"), "pending scatter is not available after 11 clears")
	# Component-level combat fixture; never expose a playable unlock for this test.
	check(game.loadout_bridge.install("port", 0, "spread", "spread"), "controlled install of retained scatter model")
	var cfg: Dictionary = game.loadout_bridge.config("port_0")
	if not cfg.is_empty():
		game.progression.wave_index = 0 # fixed opening targets for retained fan test
		game._start_trial_battle()
		game._select_sector("port", 0)
		var target = game.get_node("Interceptors").get_child(0)
		target.set_physics_process(false)
		target.hp = 1000.0
		# Headless backend cannot capture mouse; exercise the same manual fire method.
		var adapter = game.loadout_bridge.slots.port_0.adapter
		adapter.sync_joints()
		var pose: Dictionary = adapter.muzzle_pose(0)
		target.global_position = pose.position + pose.direction * 20.0
		var shot = game._fire_sub_gun()
		var shots = game.get_node("TrialProjectiles").get_children()
		check(shot != null and shots.size() == int(cfg.pellet_count), "manual fire creates discrete pellets")
		if shots.size() > 1:
			check(shots[0].direction.dot(shots[-1].direction) < 0.99999, "pellets fan out")
			var wing = game.get_node("Interceptors").get_child(1)
			wing.set_physics_process(false)
			wing.hp = 1000.0
			wing.global_position = pose.position + shots[-1].direction * 20.0
			for i in range(12): await physics_frame
			check(target.hp < 1000.0 and wing.hp < 1000.0, "manual volley damages two nearby enemies")
		else:
			check(false, "manual volley damages two nearby enemies")
		for s in game.get_node("TrialProjectiles").get_children(): s.queue_free()
		await process_frame
		target.hp = 1000.0
		target.global_position = pose.position + Vector3(-20, 0, 0)
		var auto = game.get_node("TrialAutoTurrets")
		var fired: bool = auto._fire_at("port_0", target)
		shots = game.get_node("TrialProjectiles").get_children()
		check(fired and shots.size() == int(cfg.pellet_count), "automatic fire creates the same fan")
		for i in range(12): await physics_frame
		check(target.hp < 1000.0, "automatic pellets damage a real nearby enemy")
	game.queue_free()
	await process_frame
	print("SCATTER failures=", failures)
	quit(failures)
