extends SceneTree
## 真实各炮输入；人为设定敌机起点并沿炮口轴接近，验证运动目标而非完整实战。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	var target: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	var failures := 0
	for sector in ["main", "port", "starboard", "dorsal"]:
		if sector == "main":
			scene._sector = ""
			scene._set_view(0)
		else:
			scene._select_sector(sector, 0)
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		right.pressed = true
		scene._input(right)
		var muzzle: Node3D = scene.main_muzzle if sector == "main" else scene._sub_joint("Muzzle")
		var forward := muzzle.global_basis.y.normalized()
		target.hp = 20.0
		target.global_position = muzzle.global_position + forward * 30.0
		target.ship_center = muzzle.global_position - forward * 30.0
		target.attack_range = 1.0
		# 在测试中固定其追逐点；不把受控运动当成自然战斗。
		target.target_provider = func(_origin: Vector3, _preferred: String) -> Dictionary: return {"key": "main", "position": target.ship_center}
		target.phase = "intercept"
		target._heading = Vector3.ZERO
		target._target_key = ""
		target.set_physics_process(true)
		var start := target.global_position
		var left := InputEventMouseButton.new()
		left.button_index = MOUSE_BUTTON_LEFT
		left.pressed = true
		scene._input(left)
		await create_timer(0.4).timeout
		var moved: bool = target.global_position.distance_to(start) > 1.0
		var hit: bool = absf(target.hp - 10.0) < 0.01
		var notice: bool = scene._hit_notice.text.contains("命中")
		print("MOVING_HIT ", sector, " moved=", moved, " hit=", hit, " notice=", notice)
		if sector == "main":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://evidence/trial_hit_feedback.png")
		if not moved or not hit or not notice:
			failures += 1
		target.set_physics_process(false)
	# 弹道偏离目标的受控未命中验证。
	scene._sector = ""
	scene._set_view(0)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var muzzle: Node3D = scene.main_muzzle
	var forward := muzzle.global_basis.y.normalized()
	target.hp = 20.0
	target.global_position = muzzle.global_position + forward * 30.0 + Vector3.RIGHT * 15.0
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	scene._input(left)
	await create_timer(0.5).timeout
	var missed: bool = absf(target.hp - 20.0) < 0.01
	print("INTENTIONAL_MISS=", missed)
	if not missed:
		failures += 1
	print("MOVING_HIT_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
