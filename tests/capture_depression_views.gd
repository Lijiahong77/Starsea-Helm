extends SceneTree
## 人为冻结敌机，只检查实际接管相机各下俯角，不代表战斗中动态遮挡验收。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	for sector in ["main", "port", "starboard", "dorsal"]:
		var slots := 1 if sector == "main" else 2
		if sector != "main":
			scene._on_refit_changed(sector, 1, "重炮")
		for slot in range(slots):
			if sector == "main":
				scene._sector = ""
				scene._set_view(0)
			else:
				scene._select_sector(sector, slot)
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			var angles := [-20, -10, -5, 0] if sector == "main" else [-20]
			for angle in angles:
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(0, (scene._pitch - deg_to_rad(float(angle))) / scene.MOUSE_SENSITIVITY)
				scene._input(motion)
				await RenderingServer.frame_post_draw
				# 文件名写实际角度，避免参数改变后把旧截图误标为更大的下俯角。
				var file := "res://evidence/inspection_down_%s_%d_request%d_actual%d.png" % [sector, slot, angle, roundi(rad_to_deg(scene._pitch))]
				root.get_texture().get_image().save_png(file)
				print("CAPTURE ",file," actual=",rad_to_deg(scene._pitch))
	scene.queue_free()
	quit(0)
