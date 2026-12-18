extends SceneTree
## Controlled ninth wave, normal pool, unlock gates, actors and combat. No forced hits or targets.
const WINDOW := 600
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label_: String) -> void:
	print(("PASS " if ok else "FAIL ") + label_)
	if not ok: failures += 1

func tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)

func on_hit(_hp: float, _destroyed: bool, source: String, enemy: Node3D, sample: Dictionary) -> void:
	if source != "port_0": return
	sample.hits += 1
	if enemy.get_meta("spawn_direction", "") == "port": sample.extra_hits += 1
	if "interference" in enemy and enemy.interference.remaining > 0 and enemy.interference.movement < 1 and enemy.interference.attack < 1:
		sample.slow_hits += 1

func observe_a_fit(model: String) -> Dictionary:
	seed(411)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var g = current_scene
	if not g.has_method("preview_next_wave"): check(false, "playable scene loaded"); return {}
	# Advance progression in the fixture, not the spawn pool, gun stats, or enemy HP.
	for wave in 8:
		g.progression.start_wave()
		g.progression.clear_wave()
	var t = g.tactical
	t.begin_run(0)
	var wave: Dictionary = g.preview_next_wave()
	if wave.tactical.get("id") != "crossfire": check(false, "wave nine seed 0 draws crossfire"); return {}
	var rng_before: int = t._rng.state
	g._set_voyage_phase("docked")
	var dock=g.dock_console
	var helper=preload("res://tests/voyage_arrival.gd")
	var warning: String = helper.below(helper.labels(dock.side),"下段预警")
	var initial_fit: Dictionary = g.loadout.duplicate(true)
	tap(KEY_B)
	await process_frame
	if not helper.press(dock,"Slot_port_0") or not helper.press(dock,"Option_"+model):check(false, model + " selectable on B"); return {}
	await process_frame
	if model == "interference":
		check(dock.status.is_visible_in_tree() and dock.status.text.contains("命中后减慢飞行和攻击"), "candidate explains on-hit effect before committing")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_jpg("res://evidence/forecast-fit-choice.jpg",0.96)==OK,"captured ninth-wave decision")
	check(helper.below(helper.labels(dock.side),"下段预警")==warning and warning.contains("额外接触：左舷发现拦截机。") and not warning.contains("右舷"), model + " B and dock show identical single bearing")
	check(g.preview_next_wave() == wave and t._rng.state == rng_before and t._last_id.is_empty() and initial_fit == g.loadout, model + " repeated previews commit nothing")
	check(await helper.install(dock),model+" confirmed fit finishes")
	tap(KEY_ESCAPE)
	var expected_fit := initial_fit.duplicate(true)
	expected_fit.port[0] = model
	check(g.loadout == expected_fit, model + " only port 1 replaced")
	var launched := []
	g.playable_wave_started.connect(func(_i, composition): launched.append(composition))
	var sample := {"rounds":0, "hits":0, "extra_hits":0, "slow_hits":0, "spawn":[], "wave":wave}
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(shot):
		if "auto_source" in shot and shot.auto_source == "port_0": sample.rounds += 1)
	tap(KEY_SPACE)
	if g._battle_state != "active": check(false, "space launches wave"); return {}
	check(launched == [wave] and t._last_id == "crossfire" and t._rng.state == wave.tactical.next_rng_state, model + " launch commits precisely the forecast")
	var port_extras := 0
	for enemy in g.get_node("Interceptors").get_children():
		var kind: String = enemy.get_meta("enemy_kind", "interceptor")
		var pos: Vector3 = g.get_node("Ship").to_local(enemy.global_position)
		var side: String = enemy.get_meta("spawn_direction", "")
		if side == "port" and kind == "interceptor" and pos.x < -absf(pos.z): port_extras += 1
		sample.spawn.append([kind, pos, enemy.hp, side])
		enemy.damaged.connect(on_hit.bind(enemy, sample))
	check(port_extras == 2 and sample.spawn.size() == wave.total, model + " forecast matches physical extra flight at launch")
	for tick in WINDOW: await physics_frame
	print("AB wave=", g.progression.wave_index, " recipe=crossfire seed=", t.run_seed, " spawned=", sample.spawn.size(), " ticks=", WINDOW, " port_0=", model, " rounds=", sample.rounds, " launch_roster_hits=", sample.hits, " port_extra_hits=", sample.extra_hits, " slowed_hits=", sample.slow_hits)
	return sample

func run() -> void:
	var rapid := await observe_a_fit("rapid")
	var control := await observe_a_fit("interference")
	if not rapid.is_empty() and not control.is_empty():
		check(rapid.wave == control.wave and rapid.spawn == control.spawn, "same encounter including actual starting positions and HP")
		check(rapid.rounds > control.rounds and control.rounds > 0, "rapid delivers more physical rounds in the same window")
		check(rapid.extra_hits > 0 and control.extra_hits > 0 and rapid.slow_hits == 0 and control.slow_hits > 0, "both hit the added flight; only interference impairs flight and attack")
	print("MIXED_REFIT_AB failures=", failures)
	unload_current_scene()
	await process_frame
	quit(failures)
