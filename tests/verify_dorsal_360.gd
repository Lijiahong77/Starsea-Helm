extends SceneTree
## 图形测试：两门顶炮向左右各转过一整圈，检查跨 ±180° 接缝的连续鼠标操作及向后开火。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	scene._on_refit_changed("dorsal", 1, "重炮")
	var failures := 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/dorsal_360"))
	for slot in range(2):
		for sign_value in [-1, 1]:
			scene._select_sector("dorsal", slot)
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			var center: float = scene._yaw
			var previous := center
			var total := 0.0
			var max_error := 0.0
			var backward := false
			var aligned := true
			var shot_ok := false
			for step in range(36):
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(-100 * sign_value, 0)
				scene._input(motion)
				var delta: float = wrapf(scene._yaw - previous, -PI, PI)
				total += delta
				max_error = maxf(max_error, absf(delta - sign_value * 0.2))
				previous = scene._yaw
				var muzzle: Node3D = scene._sub_joint("Muzzle")
				var forward := muzzle.global_basis.y.normalized()
				aligned = aligned and forward.dot(-scene.camera.global_basis.z.normalized()) > 0.99
				if step == 15:
					# 相对初始方向已约转到背后。
					backward = cos(wrapf(scene._yaw - center, -PI, PI)) < -0.98
					var origin := muzzle.global_position
					var left := InputEventMouseButton.new()
					left.button_index = MOUSE_BUTTON_LEFT
					left.pressed = true
					scene._input(left)
					var shots := scene.get_node("TrialProjectiles").get_children()
					if shots.size() > 0:
						var shot: Node3D = shots.back()
						shot_ok = shot.global_position.distance_to(origin) < 0.001 and (shot.direction as Vector3).distance_to(forward) < 0.001
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://evidence/dorsal_360/rear_slot%d_dir%d.png" % [slot, sign_value])
					# 朝后并下俯到原有限位，检查实际画面；然后恢复原俯仰继续水平旋转测试。
					var saved_pitch: float = scene._pitch
					var down := InputEventMouseMotion.new()
					down.relative = Vector2(0, 500)
					scene._input(down)
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://evidence/dorsal_360/rear_down_slot%d_dir%d.png" % [slot, sign_value])
					var restore := InputEventMouseMotion.new()
					restore.relative = Vector2(0, (scene._pitch - saved_pitch) / scene.MOUSE_SENSITIVITY)
					scene._input(restore)
			var ok := absf(total) > TAU and max_error < 0.01 and backward and aligned and shot_ok
			print("DORSAL360 slot=",slot," sign=",sign_value," degrees=",rad_to_deg(total)," maxerr=",max_error," rear=",backward," aligned=",aligned," shot=",shot_ok," ok=",ok)
			if not ok:
				failures += 1
	print("DORSAL_360_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
