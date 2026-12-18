extends SceneTree
## 实际右键接管和鼠标下拉：主炮限制到 5°，三组副炮保持 20°。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	var failures := 0
	for sector in ["main", "port", "starboard", "dorsal"]:
		if sector != "main":
			scene._on_refit_changed(sector, 1, "重炮")
		var count := 1 if sector == "main" else 2
		for slot in range(count):
			if sector == "main":
				scene._sector = ""
				scene._set_view(0)
			else:
				scene._select_sector(sector, slot)
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			var move := InputEventMouseMotion.new()
			move.relative = Vector2(0, 1000)
			scene._input(move)
			var degrees: float = rad_to_deg(scene._pitch)
			var expected := -5.0 if sector == "main" else -20.0
			var limit_ok := absf(degrees - expected) < 0.01
			var camera_ok: bool = absf(rad_to_deg(scene.camera.rotation.x) - expected) < 0.01
			var muzzle: Node3D = scene.main_muzzle if sector == "main" else scene._sub_joint("Muzzle")
			var forward := muzzle.global_basis.y.normalized()
			var aligned: bool = forward.dot(-scene.camera.global_basis.z.normalized()) > 0.99
			var origin := muzzle.global_position
			var left := InputEventMouseButton.new()
			left.button_index = MOUSE_BUTTON_LEFT
			left.pressed = true
			scene._input(left)
			var shots := scene.get_node("TrialProjectiles").get_children()
			var shot: Node3D = shots.back()
			var correct: bool = shot.global_position.distance_to(origin) < 0.001 and (shot.direction as Vector3).distance_to(forward) < 0.001
			print("DEPRESSION ",sector," slot=",slot," degrees=",degrees," limit=",limit_ok," camera=",camera_ok," aligned=",aligned," shot=",correct)
			if not limit_ok or not camera_ok or not aligned or not correct:
				failures += 1
	print("DEPRESSION_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
