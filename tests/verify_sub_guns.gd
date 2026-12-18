extends SceneTree
## 六个副炮通过实际输入接管、旋转、从当前炮口发射；自动装配第二槽仅用于测试。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var failures := 0
	for sector in ["port", "starboard", "dorsal"]:
		scene._on_refit_changed(sector, 1, "重炮")
		for slot in range(2):
			scene._select_sector(sector, slot)
			var suffix := "_001" if slot == 1 else ""
			var prefix: String = {"port": "Port", "starboard": "Starboard", "dorsal": "Dorsal"}[sector]
			var muzzle := scene.get_node("Ship").find_child(prefix + "_Muzzle" + suffix, true, false) as Node3D
			var before := muzzle.global_basis.y.normalized()
			var right := InputEventMouseButton.new()
			right.button_index = MOUSE_BUTTON_RIGHT
			right.pressed = true
			scene._input(right)
			var active: bool = scene.get("_main_control")
			var move := InputEventMouseMotion.new()
			move.relative = Vector2(-60, -80)
			scene._input(move)
			var forward := muzzle.global_basis.y.normalized()
			var moved := before.distance_to(forward) > 0.03
			var aim: Vector3 = -scene.camera.global_basis.z.normalized()
			var aligned := forward.dot(aim) > 0.99
			var pivot: Vector3 = scene._sub_joint("Pitch").global_position
			var flat_forward := Vector3(aim.x, 0, aim.z).normalized()
			var behind: float = (pivot - scene.camera.global_position).dot(flat_forward)
			var camera_behind := behind > 0.9
			var origin := muzzle.global_position
			var old_count: int = scene.get_node("TrialProjectiles").get_child_count()
			var left := InputEventMouseButton.new()
			left.button_index = MOUSE_BUTTON_LEFT
			left.pressed = true
			scene._input(left)
			var shots := scene.get_node("TrialProjectiles").get_children()
			var fired: bool = shots.size() == old_count + 1
			var correct := false
			if fired:
				var shot: Node3D = shots.back()
				correct = shot.global_position.distance_to(origin) < 0.001 and (shot.get("direction") as Vector3).distance_to(forward) < 0.001
			print(sector, " slot=", slot, " active=", active, " moved=", moved, " aligned=", aligned, " muzzle=", correct, " behind=", behind)
			if not active or not moved or not aligned or not correct or not camera_behind:
				failures += 1
	print("SUB_GUN_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
