extends SceneTree
## Real entry and viewport events. Dummy display cannot capture a physical pointer;
## only the two OS capture queries are replaced in a private in-memory base script.
var game
var failures := 0
var dummy_capture: GDScript
func _initialize() -> void: _run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func button(i: MouseButton, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = i
	e.pressed = down
	root.push_input(e, true)
func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e, true)
func ticks(n: int) -> void:
	for i in n: await physics_frame
func setup_fit(id: String) -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.trial_auto_enabled = false
	game.progression.crisis_cleared = 10
	check(game.equip_main_variant(id), "controlled refit " + id)
	key(KEY_SPACE)
	for enemy in game.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(0, 0, 300)
	for k in game._turret_health:
		if k != "main": game._turret_health[k] = 0.0
	button(MOUSE_BUTTON_RIGHT)
	check(game._main_control and game._wave_active(), "Space starts, RMB takes main")
func add_enemy(kind: String, at: Vector3) -> Node3D:
	game._spawn_wave_member(kind, at, 1.0, "", "")
	var enemy = game.get_node("Interceptors").get_child(-1)
	enemy.set_physics_process(false)
	enemy.max_hp = 100.0
	enemy.hp = 100.0
	return enemy
func point(distance: float, side := 0.0) -> Vector3:
	return game.main_muzzle.global_position + game.main_muzzle.global_basis.y.normalized() * distance + Vector3.RIGHT * side
func _run() -> void:
	if DisplayServer.get_name() == "headless":
		var path := "res://scripts/whitebox/whitebox_view.gd"
		var code := FileAccess.get_file_as_string(path)
		dummy_capture = GDScript.new()
		dummy_capture.source_code = code.replace("Input.mouse_mode != Input.MOUSE_MODE_CAPTURED", "_ui_mode").replace("Input.mouse_mode == Input.MOUSE_MODE_CAPTURED", "not _ui_mode")
		if dummy_capture.reload() != OK: quit(1); return
		dummy_capture.take_over_path(path)
		print("HEADLESS: native capture query substituted; viewport events delivered normally")
	await setup_fit("starburst")
	var a = add_enemy("interceptor", point(38))
	var b = add_enemy("interceptor", point(38, -5))
	button(MOUSE_BUTTON_LEFT)
	var shot = game._alternate_main.shell
	check(is_instance_valid(shot), "LMB launches physical starburst")
	if not is_instance_valid(shot): quit(1); return
	var start: Vector3 = shot.global_position
	button(MOUSE_BUTTON_LEFT, false)
	await ticks(25)
	check(is_instance_valid(shot) and start.distance_to(shot.global_position) > 15 and a.hp == 100, "shell travels; release does not explode")
	game._update_weapon_cooldown()
	check(game._cooldown_bar.visible and game._cooldown_bar.value > 0 and game._cooldown_bar.value < 1, "starburst reticle reload")
	button(MOUSE_BUTTON_LEFT)
	check(is_instance_valid(shot) and not shot.is_queued_for_deletion() and a.hp == 100 and b.hp == 100, "second LMB cannot detonate a flying round")
	await ticks(17)
	check(a.hp == 84 and b.hp == 84, "impact damages direct and nearby target exactly once")
	button(MOUSE_BUTTON_LEFT, false)
	var remaining: float = game._manual_cooldowns.main
	game.progression.crisis_cleared = 8
	game._rescale_main_reload(8)
	check(is_equal_approx(game._manual_cooldowns.main, remaining), "wave 8 preserves nonstandard reload")
	button(MOUSE_BUTTON_RIGHT)
	var near = add_enemy("interceptor", point(15, -12))
	var out = add_enemy("interceptor", point(102))
	game.trial_auto_enabled = true
	game.get_node("TrialAutoTurrets").cooldowns.main = 0.0
	await ticks(40)
	print("auto star HP ", [a.hp, b.hp, near.hp, out.hp])
	check(a.hp == 68 and b.hp == 68 and near.hp == 100 and out.hp == 100, "auto favors cluster; contact blast hits both")
	await setup_fit("beam")
	var shield = add_enemy("armored", point(33))
	var rear = add_enemy("interceptor", point(56))
	var initial: float = shield.shield_hp
	button(MOUSE_BUTTON_LEFT)
	await ticks(22)
	print("beam shield ", initial, " -> ", shield.shield_hp, "; hull ", shield.hp)
	check(game._alternate_main.has_beam() and shield.shield_hp < initial - 3 and shield.hp == 100 and rear.hp == 100, "held beam repeats on first shield, no piercing")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(150, 0)
	root.push_input(motion, true)
	var second = add_enemy("interceptor", point(40))
	var shield_after: float = shield.shield_hp
	await ticks(22)
	check(second.hp < 100 and shield.shield_hp == shield_after, "held beam follows mouse onto another target")
	button(MOUSE_BUTTON_LEFT, false)
	var hp_after: float = second.hp
	await ticks(12)
	check(not game._alternate_main.has_beam() and second.hp == hp_after, "LMB release stops damage")
	game._update_weapon_cooldown()
	var fraction: float = 1.0 - game._manual_cooldowns.main / game._alternate_main.config.beam.manual_interval
	check(game._cooldown_bar.visible and fraction > 0.0 and fraction < 1.0 and absf(game._cooldown_bar.value - fraction) < 0.02, "reticle reports beam recovery after release")
	button(MOUSE_BUTTON_LEFT)
	await ticks(22)
	check(game._alternate_main.has_beam(), "held trigger resumes after release cooldown")
	key(KEY_5)
	check(not game._alternate_main.has_beam(), "leaving main view stops manual channel")
	game.trial_auto_enabled = true
	game.get_node("TrialAutoTurrets").cooldowns.main = 0.0
	await ticks(28)
	check(game._alternate_main.has_beam() and game._alternate_main.automatic and shield.shield_hp < shield_after, "auto beam damages shield")
	for enemy in [shield, second, rear]: enemy.global_position = Vector3(0, 0, 300)
	await ticks(3)
	check(not game._alternate_main.has_beam() and game.get_node("TrialAutoTurrets")._select_target("main") == null, "out-of-range/arc cannot sustain channel")
	second.global_position = point(30)
	game.get_node("TrialAutoTurrets").cooldowns.main = 0.0
	await ticks(5)
	check(game._alternate_main.has_beam(), "auto re-acquires")
	second.hp = 1000.0
	await ticks(180)
	check(not game._alternate_main.has_beam(), "automatic laser also reaches its cap")
	game._apply_enemy_damage("main", 9999)
	check(not game._alternate_main.has_beam() and not game._wave_active(), "loss stops beam")
	await setup_fit("beam")
	var dummy = add_enemy("interceptor", point(36))
	dummy.hp = 1000.0
	var cap_ticks := ceili(float(game._alternate_main.config.beam.get("max_channel_seconds", 3.0)) * Engine.physics_ticks_per_second)
	button(MOUSE_BUTTON_LEFT)
	await ticks(cap_ticks - 2)
	check(game._alternate_main.has_beam(), "laser remains on up to its limit")
	game._update_weapon_cooldown()
	check(game._cooldown_bar.value < 0.05, "reticle shows nearly exhausted channel")
	await ticks(4)
	var after_cap: float = dummy.hp
	check(not game._alternate_main.has_beam(), "laser cuts off while trigger is still held")
	await ticks(12)
	check(dummy.hp == after_cap, "no damage during forced recovery")
	await ticks(24)
	check(game._alternate_main.has_beam() and dummy.hp < after_cap, "held trigger starts a fresh burst only after recovery")
	button(MOUSE_BUTTON_LEFT, false)
	await ticks(32)
	button(MOUSE_BUTTON_LEFT)
	await ticks(2)
	for enemy in game.get_node("Interceptors").get_children(): enemy.take_trial_damage(99999.0)
	check(game._battle_state == "preparing" and not game._alternate_main.has_beam() and not game._alternate_main.held, "clear cancels beam and trigger")
	game.queue_free()
	await process_frame
	print("ALTERNATE_MAIN_INPUTS failures=", failures)
	quit(failures)
