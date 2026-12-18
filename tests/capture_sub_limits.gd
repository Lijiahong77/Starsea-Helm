extends SceneTree
## 显示验证：两侧、顶部各两门，检查左右极限和最低俯角的真实接管画面。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for sector in ["port", "starboard", "dorsal"]:
		scene._on_refit_changed(sector, 1, "重炮")
		for slot in range(2):
			for side in [-1, 1]:
				scene._select_sector(sector, slot)
				var right := InputEventMouseButton.new()
				right.button_index = MOUSE_BUTTON_RIGHT
				right.pressed = true
				scene._input(right)
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(side * 1000, 1000)
				scene._input(motion)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://evidence/limit_%s_%d_%d.png" % [sector, slot + 1, side])
				print("LIMIT_CAPTURE ", sector, " ", slot, " ", side)
	scene.queue_free()
	quit()
