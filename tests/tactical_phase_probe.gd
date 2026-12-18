extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.trial_auto_enabled = false
	scene.tactical.data.sequence = {}
	var t = scene.tactical
	var f = scene.enemy_factory
	var ctx := {"cleared_total": 0, "enemy_first_wave": {"bomber": 9, "jammer": 15}}
	var failures := 0
	var checks := []
	var original_pool: Array = t.data.phases[0].pool.duplicate(true)
	t.data.phases[0].pool = [{"id":"side_bomber"}]
	checks.append([t.resolve(8, f, "", ctx).legacy, "locked enemy excluded"])
	ctx.enemy_first_wave.bomber = 4
	checks.append([t.resolve(8, f, "", ctx).id == "side_bomber", "introduced enemy eligible"])
	t.data.phases[0].pool = [{"id":"side_jammer", "min_cleared":7}]
	ctx.enemy_first_wave.jammer = 6
	checks.append([t.resolve(10, f, "", ctx).legacy, "clear prerequisite excludes"])
	ctx.cleared_total = 7
	checks.append([t.resolve(10, f, "", ctx).id == "side_jammer", "prerequisite enables"])
	t.data.phases[0].pool = original_pool
	t.begin_run(123)
	checks.append([t.resolve(8, f, "", ctx).id == t.resolve(8, f, "", ctx).id, "retry deterministic"])
	for i in range(1, 8): checks.append([t.resolve(i, f).legacy, "legacy %d" % i])
	checks.append([scene.progression.compose(3).bomber == 0 and scene.progression.compose(4).bomber > 0 and scene.progression.compose(5).armored > 0 and scene.progression.compose(6).jammer > 0 and scene.progression.compose(7).drone_carrier > 0, "legacy introduction waves"])
	t.data.phases[0].pool = [{"id": "side_bomber", "weight": 2}, {"id": "high_interceptor", "weight": 1}]
	var a: Dictionary = t.resolve(8, f, "", ctx)
	t.commit_selection(a)
	checks.append([t.resolve(9, f, "", ctx).id != a.id, "weighted selection avoids immediate repeat"])
	t.data.phases[0].pool = [{"id": "side_bomber", "min_cleared": 100}]
	checks.append([t.resolve(8, f, "", ctx).legacy, "empty eligible pool falls back to legacy"])
	t.data.phases[0].pool = original_pool
	t.data.sequence["8"] = "crossfire"
	checks.append([t.resolve(8, f, "", ctx).id == "crossfire", "sequence override"])
	t.data.sequence.erase("8")
	scene.progression.wave_index = 7
	var chosen: Dictionary = scene.tactical.resolve(8, scene.enemy_factory, "", {"cleared_total": scene.progression.cleared_total, "enemy_first_wave": {"bomber": int(scene.progression._wave.bomber_start_crisis), "armored": int(scene.progression.armored_trial.first_wave), "jammer": int(scene.progression.support_trial.jammer_first_wave), "drone_carrier": int(scene.progression.support_trial.carrier_first_wave)}})
	scene._start_trial_battle()
	var ok: bool = scene._battle_state == "active" and not chosen.get("legacy", true) and scene._tactical_hint.contains(chosen.recipe.name)
	checks.append([ok and scene._alive.size() == scene._enemy_total and scene.get_node("Interceptors").get_child_count() == scene._enemy_total, "real spawn accounting"])
	for enemy in scene.get_node("Interceptors").get_children(): enemy.take_trial_damage(99999.0)
	checks.append([scene._battle_state == "preparing" and scene.progression.cleared_total == 1 and scene.progression.wave_index == 8, "pooled clear"])
	checks.append([await preload("res://tests/voyage_arrival.gd").wait_for_dock(scene), "docked after pooled clear"])
	scene._start_trial_battle()
	scene._end_trial_battle("defeat")
	checks.append([scene.progression.cleared_total == 1 and not scene.progression.active, "defeat no credit"])
	scene._restart_playable()
	checks.append([scene.progression.wave_index == 0 and scene.progression.cleared_total == 1, "restart progression"])
	t.data.phases[0].pool[0].id = "missing"
	scene.progression.wave_index = 7
	scene._start_trial_battle()
	checks.append([scene._battle_state == "preparing" and scene.progression.wave_index == 7 and scene.progression.cleared_total == 1 and scene._alive.is_empty(), "unknown recipe blocks start"])
	t.data.phases[0].pool[0].id = "side_bomber"
	t.data.phases[0].pool[0].weight = 0
	scene._start_trial_battle()
	checks.append([scene._battle_state == "preparing" and scene.progression.wave_index == 7 and scene._alive.is_empty(), "invalid pool blocks start"])
	for item in checks:
		print(("PASS " if item[0] else "FAIL ") + item[1])
		if not item[0]: failures += 1
	print("PHASE_FAILURES=", failures)
	scene.queue_free()
	await process_frame
	quit(failures)
