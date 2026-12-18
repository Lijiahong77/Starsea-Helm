extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func tick_enemy(enemy: Node3D) -> void:
	if enemy.get_meta("enemy_kind") == "interceptor": enemy.advance(0.01)
	else: enemy._physics_process(0.01)
func _run() -> void:
	var scene = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.trial_auto_enabled = false
	var groups := []
	for kind in ["interceptor", "bomber", "jammer", "drone_carrier"]:
		groups.append({"kind":kind, "count":1, "direction":"port", "target":"starboard", "target_policy":"sustained"})
	scene.tactical.data.recipes.focus_test = {"name":"focus", "groups":groups}
	scene.set_tactical_trial_override("focus_test")
	scene._start_trial_battle()
	var enemies: Array = scene.get_node("Interceptors").get_children()
	check(enemies.size() == 4, "configured group members spawn")
	for enemy in enemies: enemy.set_physics_process(false)
	var fighter = enemies[0]
	fighter.phase = "orbit"
	fighter._phase_time = 0.0
	fighter.advance(0.01)
	fighter.advance(0.01)
	check(fighter._target_key == "starboard_0", "interceptor preference survives orbit transition")
	for enemy in enemies.slice(0, 3):
		enemy._target_key = ""
		tick_enemy(enemy)
		check(enemy._target_key == "starboard_0", str(enemy.get_meta("enemy_kind")) + " reacquires focus after reset")
	check(scene.loadout_bridge.install("starboard", 1, "point_defense", "flak"), "install real second mount before restoring its health")
	scene._turret_health["starboard_1"] = 100.0
	scene._turret_health["starboard_0"] = 0.0
	for enemy in enemies.slice(0, 3):
		tick_enemy(enemy)
		check(enemy._target_key == "starboard_1", str(enemy.get_meta("enemy_kind")) + " chooses surviving sector slot")
	scene._turret_health["starboard_1"] = 0.0
	for enemy in enemies.slice(0, 3):
		tick_enemy(enemy)
		check(not enemy._target_key.begins_with("starboard_"), str(enemy.get_meta("enemy_kind")) + " falls back when sector lost")
	scene._turret_health["starboard_0"] = 100.0
	for enemy in enemies.slice(0, 3):
		tick_enemy(enemy)
		check(enemy._target_key == "starboard_0", str(enemy.get_meta("enemy_kind")) + " returns when sector recovers")
	for enemy in [enemies[1], enemies[2]]:
		var marker := "Bomber_Muzzle" if enemy == enemies[1] else "Jammer_Muzzle"
		var muzzle: Node3D = enemy.find_child(marker, true, false)
		var target: Vector3 = scene._turret_position("starboard_0")
		for i in range(4): enemy.visual.look_at(enemy.visual.global_position + (target - muzzle.global_position), Vector3.UP, true)
		var before: int = scene.enemy_factory.get_child_count()
		var hp: float = scene._turret_health["starboard_0"]
		if enemy == enemies[1]: scene.enemy_factory._on_attack(enemy)
		else: scene.enemy_factory._on_support_attack(enemy)
		check(scene.enemy_factory.get_child_count() == before + 1, str(enemy.get_meta("enemy_kind")) + " fires at focused target")
		if scene.enemy_factory.get_child_count() == before + 1:
			var shot = scene.enemy_factory.get_child(before)
			check(shot.target_key == "starboard_0" and shot.direction.dot(muzzle.global_basis.z.normalized()) > 0.9999 and scene._turret_health["starboard_0"] == hp, "focus shot uses muzzle direction without instant damage")
			shot.direction = Vector3.UP
			shot._physics_process(4.0)
			check(scene._turret_health["starboard_0"] == hp and not scene.is_turret_jammed("starboard_0"), "focus shot can miss without effect")
	var carrier = enemies[3]
	carrier._target_key = "port_0"
	tick_enemy(carrier)
	check(carrier._target_key == "port_0", "carrier retains legacy target selection")
	for tick in 2400:
		carrier._physics_process(1.0 / 60.0)
		if carrier.launched > 0: break
	var drone: Node3D = null
	for enemy in scene.get_node("Interceptors").get_children():
		if enemy.has_meta("drone_surrogate"): drone = enemy
	check(drone != null and not drone.has_meta("target_policy"), "carrier drones do not inherit focus")
	scene.tactical.data.recipes.focus_test.groups[0].target_policy = "invalid"
	check(scene.tactical.resolve(1, scene.enemy_factory, "focus_test").is_empty(), "invalid policy rejected")
	print("FOCUS_FAILURES=", failures)
	scene.queue_free()
	await process_frame
	quit(failures)
