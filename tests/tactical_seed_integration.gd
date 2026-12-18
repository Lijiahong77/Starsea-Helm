extends SceneTree
var failures := 0
var fail_spawn := true
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func build(factory: Node, position: Vector3, parent: Node3D) -> Node3D:
	if fail_spawn: return null
	return factory.spawn_enemy("interceptor", position, parent)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.trial_auto_enabled = false
	var t = scene.tactical
	t.begin_run(123)
	scene.progression.wave_index = 7
	scene.enemy_factory.register_enemy_kind("retry_test", build)
	t.data.recipes["retry_test"] = {"name":"retry", "groups":[{"kind":"retry_test", "count":1, "direction":"front", "target":"main"}]}
	t.data.phases[0].pool = [{"id":"retry_test"}]
	var before: int = t._rng.state
	var preview: Dictionary = t.resolve(8, scene.enemy_factory)
	var forecast: Dictionary = scene.preview_next_wave()
	check(scene.preview_next_wave() == forecast and forecast.tactical == preview and t._rng.state == before and t._last_id.is_empty() and scene.progression.wave_index == 7, "repeated station forecasts do not advance history, progression or the RNG")
	var observed := []
	scene.playable_wave_started.connect(func(_wave, composition): observed.append(composition.duplicate(true)))
	scene._start_trial_battle()
	check(scene._battle_state == "preparing" and scene.progression.wave_index == 7 and scene._alive.is_empty() and t._rng.state == before and t._last_id == "", "partial failure rolls back RNG, history and progression")
	check(t.resolve(8, scene.enemy_factory).id == preview.id and t.resolve(8, scene.enemy_factory).next_rng_state == preview.next_rng_state, "retry preserves resolved selection")
	fail_spawn = false
	scene._start_trial_battle()
	check(scene._battle_state == "active" and t._last_id == "retry_test" and t._rng.state == preview.next_rng_state and scene._alive.size() == scene._enemy_total, "successful spawn commits exactly once")
	check(observed.size() == 1 and observed[0] == forecast and scene._alive.size() == forecast.total, "pooled forecast matches the only successful launch including actual count")
	for enemy in scene.get_node("Interceptors").get_children(): enemy.take_trial_damage(99999.0)
	check(await preload("res://tests/voyage_arrival.gd").wait_for_dock(scene), "docked after successful retry")
	var cleared_before: int = scene.progression.cleared_total
	check(cleared_before == 1 and scene._battle_state == "preparing", "successful wave earns real clear")
	scene._start_trial_battle()
	scene._end_trial_battle("defeat")
	scene._restart_playable()
	check(scene.progression.wave_index == 0 and scene.progression.cleared_total == cleared_before and t._last_id == "", "restart resets selection history but preserves clears")
	scene.progression.wave_index = 7
	var state_before: int = t._rng.state
	t.data.phases[0].pool[0].weight = 0
	scene._start_trial_battle()
	check(scene._battle_state == "preparing" and scene.progression.wave_index == 7 and t._rng.state == state_before and t._last_id == "" and scene._alive.is_empty(), "invalid pool has no selection or progression side effects")
	print("SEED_INTEGRATION_FAILURES=", failures)
	scene.queue_free()
	await process_frame
	quit(failures)
