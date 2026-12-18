extends SceneTree
## 用真实选炮、鼠标转到船后及开火路径，命中人为放在炮口后方的固定目标。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	var enemies := scene.get_node("Interceptors").get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	scene._on_refit_changed("dorsal", 1, "重炮")
	var failures := 0
	for slot in range(2):
		scene._select_sector("dorsal", slot)
		var center: float = scene._yaw
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		right.pressed = true
		scene._input(right)
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(-100, 0)
		for step in range(16):
			scene._input(motion)
		var muzzle: Node3D = scene._sub_joint("Muzzle")
		var forward := muzzle.global_basis.y.normalized()
		var behind: bool = cos(wrapf(scene._yaw - center, -PI, PI)) < -0.98
		var target: Node3D = enemies[slot]
		target.global_position = muzzle.global_position + forward * 30
		var left := InputEventMouseButton.new()
		left.button_index = MOUSE_BUTTON_LEFT
		left.pressed = true
		for hit in range(5):
			scene._input(left)
			await create_timer(0.45).timeout
		var killed := not is_instance_valid(target)
		print("REAR_TARGET slot=",slot," rear=",behind," killed=",killed)
		if not behind or not killed:
			failures += 1
	print("DORSAL_REAR_HIT_FAILURES=",failures)
	scene.queue_free()
	quit(failures)
