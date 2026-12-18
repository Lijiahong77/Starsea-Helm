extends SceneTree
## 加速失败与固定敌人清波：验证真实敌弹、失守、重开和清波回改装。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failures := 0
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	scene.trial_enemy_damage = 1000.0
	root.add_child(scene)
	current_scene = scene
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	# 固定炮口方向，用真实敌弹逐一击毁炮台；自然攻击由另一个测试覆盖。
	var shooter: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	for key in ["main", "port_0", "starboard_0", "dorsal_0"]:
		var target: Vector3 = scene._turret_position(key)
		shooter.global_position = target + Vector3(0, 0, -45)
		shooter._target_key = key
		var visual: Node3D = shooter.get_node("Interceptor")
		var muzzle: Node3D = visual.find_child("Muzzle", true, false)
		for i in range(3):
			visual.look_at(visual.global_position + (target - muzzle.global_position).normalized(), Vector3.UP, true)
		scene._on_enemy_attack_requested(shooter)
		await create_timer(0.7).timeout
	var defeat: bool = scene._battle_state == "defeat"
	var zero := true
	for hp in scene._turret_health.values():
		zero = zero and float(hp) <= 0.0
	print("REAL_ENEMY_SHOTS_DEFEAT=", defeat, " ALL_TURRETS_ZERO=", zero)
	if not defeat or not zero:
		failures += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://evidence/trial_defeat.png")
	var restart := InputEventKey.new()
	restart.keycode = KEY_R
	restart.pressed = true
	scene._input(restart)
	await create_timer(0.5).timeout
	var reset: bool = current_scene != null and current_scene != scene and current_scene.get("_battle_state") == "active"
	print("R_RESTARTS_SCENE=", reset)
	if not reset:
		failures += 1
	if current_scene != null:
		current_scene.queue_free()
	current_scene = null
	await process_frame
	var win := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(win)
	current_scene = win
	await create_timer(0.3).timeout
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	win._input(right)
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	for enemy in win.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	for enemy in win.get_node("Interceptors").get_children():
		enemy.global_position = win.main_muzzle.global_position + win.main_muzzle.global_basis.y.normalized() * 20
		for hit in range(5):
			win._input(left)
			await create_timer(0.35).timeout
	var won: bool = win._battle_state == "preparing" and win._destroyed_count == 3 and win._wave_index == 2
	print("REAL_PLAYER_SHOTS_CLEAR_WAVE=", won)
	if not won:
		failures += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://evidence/trial_victory.png")
	print("BATTLE_RESULT_FAILURES=", failures)
	win.queue_free()
	quit(failures)
