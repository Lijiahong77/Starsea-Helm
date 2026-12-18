extends SceneTree
## 人为固定目标并逐一启用炮位，验证自动炮真实发弹、命中及通知；不代表实战准确率。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	for sector in ["port", "starboard", "dorsal"]:
		scene._on_refit_changed(sector, 1, "重炮")
	var target: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	var auto := scene.get_node("TrialAutoTurrets")
	var keys := ["main", "port_0", "port_1", "starboard_0", "starboard_1", "dorsal_0", "dorsal_1"]
	var failures := 0
	for key in keys:
		for candidate in keys:
			scene._turret_health[candidate] = 100.0 if candidate == key else 0.0
		target.hp = target.max_hp
		var joints: Array = auto._joints(key)
		var muzzle: Node3D = joints[2]
		var yaw := 0.0
		if key != "main":
			var parts: PackedStringArray = key.split("_")
			var reference: Vector3 = scene.VIEWS[scene.SECTOR_VIEWS[parts[0]][int(parts[1])]][2]
			yaw = atan2(-reference.x, -reference.z)
		var pitch := deg_to_rad(10.0)
		var forward := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		target.global_position = muzzle.global_position + forward * 45.0
		auto.cooldowns.clear()
		scene._hit_notice.text = ""
		await create_timer(2.9).timeout
		var hit: bool = is_instance_valid(target) and absf(target.hp - 47.0) < 0.01
		var notice: bool = scene._hit_notice.text.contains("自动炮命中")
		print("AUTO_SLOT ",key," hit=",hit," source_notice=",notice," hp=",target.hp if is_instance_valid(target) else -1)
		if not hit or not notice:
			failures += 1
	print("AUTO_SLOTS_FAILURES=",failures)
	scene.queue_free()
	quit(failures)
