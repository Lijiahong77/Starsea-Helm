extends SceneTree
## 截取实际接管视角：测试场景临时安装第二槽，注入鼠标并发射。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	for sector in ["port", "starboard", "dorsal"]:
		scene._on_refit_changed(sector, 1, "重炮")
		for slot in range(2):
			scene._select_sector(sector, slot)
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(-20, -40)
			scene._input(motion)
			var left := InputEventMouseButton.new()
			left.button_index = MOUSE_BUTTON_LEFT
			left.pressed = true
			scene._input(left)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://evidence/sub_%s_%d.png" % [sector, slot + 1])
			# 同一真实接管路径，检查较大水平旋转和最大上仰的画面。
			motion.relative = Vector2(-800, -800)
			scene._input(motion)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://evidence/sub_%s_%d_extreme.png" % [sector, slot + 1])
			print("CAPTURED ", sector, " ", slot + 1)
	scene.queue_free()
	quit()
