extends SceneTree
## Measure rounds that actually leave the standard barrel, not just the stat table.
## Only the setup is accelerated: clear live enemy instances and freeze a test target.
var failures := 0
var ticks: Array[int] = []
var source := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func observe(shot: Node) -> void:
	if shot.get("auto_source") == source:
		ticks.append(Engine.get_physics_frames())

func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1)
		return
	await scene_changed
	var g = current_scene
	if not g.has_method("_standard_gun_interval"):
		quit(1)
		return
	for cleared in range(1, 9):
		g._start_trial_battle()
		for enemy in g.get_node("Interceptors").get_children():
			enemy.take_trial_damage(100000.0)
		await process_frame
		check(g.progression.crisis_cleared == cleared, "clear %d" % cleared)
		check(await preload("res://tests/voyage_arrival.gd").wait_for_dock(g), "arrived before next launch")
		if cleared == 7:
			check(is_equal_approx(g._standard_gun_interval(true), 0.2), "tier II not early")
	check(g._wave_reward_summary.contains("标准主炮装填 II"), "eighth receipt")
	g._start_trial_battle()
	var enemies: Array = g.get_node("Interceptors").get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(500, 500, 500)
	var target = enemies[0]
	target.hp = 10000.0
	target.global_position = g.main_muzzle.global_position + Vector3.FORWARD * 62.0
	g.get_node("TrialProjectiles").child_entered_tree.connect(observe)
	for manual in [true, false]:
		g._main_control = manual
		source = "" if manual else "main"
		ticks.clear()
		for frame in range(270):
			await physics_frame
			if manual: g._fire_main_gun()
			if ticks.size() >= 3: break
		var expected := 10 if manual else 80
		print("TIER_II ", "manual" if manual else "auto", " ticks=", ticks)
		check(ticks.size() >= 3, "three actual rounds")
		for i in range(1, ticks.size()):
			check(ticks[i] - ticks[i - 1] == expected, "expected interval %d" % expected)
	for key in g._turret_health.keys():
		g._apply_enemy_damage(key, 99999.0)
	check(g._battle_state == "defeat", "defeat")
	var press := InputEventKey.new()
	press.keycode = KEY_R
	press.pressed = true
	root.push_input(press, true)
	check(g.progression.crisis_cleared == 0 and is_equal_approx(g._standard_gun_interval(true), 0.25), "restart to base")
	print("STANDARD_RELOAD_II failures=", failures)
	quit(failures)
