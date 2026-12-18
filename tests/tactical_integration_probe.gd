extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func build_extra(factory: Node, position: Vector3, parent: Node3D) -> Node3D:
	return factory.spawn_enemy("interceptor", position, parent)
func fail_build(_factory: Node, _position: Vector3, _parent: Node3D) -> Node3D:
	return null
func _run() -> void:
	var scene = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.trial_auto_enabled = false
	scene.set_tactical_trial_override("crossfire")
	scene._start_trial_battle()
	var enemies: Array = scene.get_node("Interceptors").get_children()
	check(enemies.size() == 3 and enemies[0].global_position.x < 0 and enemies[2].global_position.x > 0, "configured crossfire spawns three on correct sides")
	check(enemies[0].get_meta("target_intent") == "starboard" and enemies[0]._target_key == "starboard_0" and enemies[2]._target_key == "port_0", "independent target intent selects existing provider key")
	scene._turret_health["starboard_0"] = 0.0
	check(scene._find_trial_target(enemies[0].global_position, enemies[0]._target_key).get("key", "") != "starboard_0", "destroyed target falls back")
	check(scene.instructions.text.contains("双侧夹击") and scene.instructions.text.contains("左舷") and scene.instructions.text.contains("右舷"), "tactical name and direction in UI")
	for enemy in enemies: enemy.take_trial_damage(99999.0)
	check(scene._battle_state == "preparing" and scene.progression.cleared_total == 1, "last configured kill clears once")
	check(await preload("res://tests/voyage_arrival.gd").wait_for_dock(scene), "docked after crossfire")
	scene.set_tactical_trial_override("high_cover")
	scene._start_trial_battle()
	enemies = scene.get_node("Interceptors").get_children()
	check(enemies.size() == 3 and enemies[0].global_position.z < 7 and enemies[1].global_position.y > 70 and enemies[1]._target_key == "dorsal_0", "front and dorsal coordinates and independent target")
	scene._end_trial_battle("defeat")
	check(not scene.progression.active and scene.progression.cleared_total == 1, "failure grants no clear")
	scene._restart_playable()
	scene.set_tactical_trial_override("")
	scene._start_trial_battle()
	check(scene._battle_state == "active" and scene._enemy_total == 4 and scene.get_node("Interceptors").get_child_count() == 4, "first wave legacy fallback preserved")
	scene._end_trial_battle("defeat")
	scene._restart_playable()
	scene.progression.wave_index = 7
	scene.tactical.begin_run(123)
	scene._start_trial_battle()
	check(scene._enemy_total == int(scene.progression.compose(8).total) + 1 and scene._alive.size() == scene._enemy_total and scene.get_node("Interceptors").get_child_count() == scene._enemy_total and scene._tactical_hint.contains("侧舷轰炸"), "natural wave eight pool augments legacy exactly once")
	scene._end_trial_battle("defeat")
	scene._restart_playable()
	scene.set_tactical_trial_override("support_screen")
	scene._start_trial_battle()
	enemies = scene.get_node("Interceptors").get_children()
	var carrier: Node3D = enemies[0]
	for tick in 2400:
		carrier._physics_process(1.0 / 60.0)
		if carrier.launched > 0: break
	var drone: Node3D = null
	for e in scene.get_node("Interceptors").get_children():
		if e.has_meta("drone_surrogate"): drone = e
	check(drone != null and scene._alive.size() == 3, "configured carrier dynamically registers drone")
	for e in enemies: e.take_trial_damage(99999.0)
	check(scene._battle_state == "active" and scene._alive.size() == 1, "configured carrier drone blocks clear")
	if drone != null: drone.take_trial_damage(99999.0)
	check(scene._battle_state == "preparing", "last configured drone clears wave")
	scene._restart_playable()
	check(scene.enemy_factory.register_enemy_kind("custom", build_extra), "extension registration")
	scene.tactical.data.recipes["custom"] = {"name":"扩展", "groups":[{"kind":"custom", "count":1, "direction":"front", "target":"main"}]}
	scene.set_tactical_trial_override("custom")
	scene._start_trial_battle()
	check(scene._battle_state == "active" and scene._alive.size() == 1, "registered extension spawns and tracks")
	scene._end_trial_battle("defeat")
	scene._restart_playable()
	scene.enemy_factory.register_enemy_kind("broken", fail_build)
	scene.tactical.data.recipes["broken"] = {"name":"失败", "groups":[{"kind":"interceptor", "count":1, "direction":"front", "target":"main"}, {"kind":"broken", "count":1, "direction":"port", "target":"auto"}]}
	scene.set_tactical_trial_override("broken")
	var before_clear: int = scene.progression.cleared_total
	scene._start_trial_battle()
	check(scene._battle_state == "preparing" and scene.progression.wave_index == 0 and scene.progression.cleared_total == before_clear and scene._alive.is_empty() and scene.get_node("Interceptors").get_child_count() == 0, "partial spawn failure rolls back without credit")
	scene.tactical.data.recipes.custom.groups[0].kind = "unknown"
	scene.set_tactical_trial_override("custom")
	var old_index: int = scene.progression.wave_index
	scene._start_trial_battle()
	check(scene._battle_state == "preparing" and not scene.progression.active and scene.progression.wave_index == old_index and scene._alive.is_empty(), "invalid config blocks start and credit")
	print("TACTICAL_FAILURES=", failures)
	scene.queue_free()
	await process_frame
	quit(failures)
