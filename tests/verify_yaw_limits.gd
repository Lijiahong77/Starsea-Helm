extends SceneTree
## 验证主炮和左右舷水平极限；顶部整圈另见 verify_dorsal_360.gd。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var failures := 0
	for sector in ["main", "port", "starboard"]:
		var slots := 2 if sector == "dorsal" else 1
		if sector == "dorsal":
			scene._on_refit_changed("dorsal", 1, "重炮")
		for slot in range(slots):
			if sector == "main":
				scene._sector = ""
				scene._set_view(0)
			else:
				scene._select_sector(sector, slot)
			var center: float = scene._yaw
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			for sign_value in [-1, 1]:
				var motion := InputEventMouseMotion.new()
				# 每次移动小于半圈，避免越过 wrapf 的 ±PI 分界。
				motion.relative = Vector2(-sign_value * 400, 1000)
				for step in range(6):
					scene._input(motion)
				var degrees: float = rad_to_deg(wrapf(scene._yaw - center, -PI, PI))
				var expected := 50.0 if sector == "main" else (90.0 if sector == "dorsal" else 60.0)
				var limit_ok := absf(degrees - sign_value * expected) < 0.05
				var muzzle: Node3D = scene.main_muzzle if sector == "main" else scene._sub_joint("Muzzle")
				var forward := muzzle.global_basis.y.normalized()
				var aligned: bool = forward.dot(-scene.camera.global_basis.z.normalized()) > 0.99
				var origin := muzzle.global_position
				var count: int = scene.get_node("TrialProjectiles").get_child_count()
				var left := InputEventMouseButton.new()
				left.button_index = MOUSE_BUTTON_LEFT
				left.pressed = true
				scene._input(left)
				var shots := scene.get_node("TrialProjectiles").get_children()
				var shot_ok := false
				if shots.size() == count + 1:
					var shot: Node3D = shots.back()
					shot_ok = shot.global_position.distance_to(origin) < 0.001 and (shot.get("direction") as Vector3).distance_to(forward) < 0.001
				var ok := limit_ok and aligned and shot_ok
				print("YAW ", sector, " slot=", slot, " sign=", sign_value, " deg=", degrees, " limit=", limit_ok, " aligned=", aligned, " shot=", shot_ok)
				if not ok:
					failures += 1
				if sector == "main" or sector == "dorsal":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://evidence/yaw_%s_%d_%d.png" % [sector, slot, sign_value])
	print("YAW_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
