extends SceneTree
## 操作实际场景的主炮与开火路径，检查模型的活动炮口而非固定坐标。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var failures := 0
	var yaw := scene.get_node("Ship").find_child("Main_Yaw", true, false) as Node3D
	var pitch := scene.get_node("Ship").find_child("Main_Pitch", true, false) as Node3D
	var muzzle := scene.get_node("Ship").find_child("Main_Muzzle", true, false) as Node3D
	if not scene.has_method("_aim_main_gun") or not scene.has_method("_fire_main_gun"):
		print("FAIL: main gun aim/fire behavior missing")
		scene.queue_free()
		quit(1)
		return
	var before_yaw := yaw.rotation.y
	var before_pitch := pitch.rotation.x
	scene.call("_aim_main_gun", 0.20, 0.12)
	var moved := absf(yaw.rotation.y - before_yaw) > 0.001 and absf(pitch.rotation.x - before_pitch) > 0.001
	print("TURRET_TWO_AXES_MOVE=", moved)
	if not moved:
		failures += 1
	# 验证发射点实时读取标记：测试实例内临时移动炮口，不写回模型。
	muzzle.position += Vector3(0.05, 0.0, 0.0)
	var origin := muzzle.global_position
	var forward := muzzle.global_basis.y.normalized()
	var shot: Node3D = scene.call("_fire_main_gun") as Node3D
	var starts_at_muzzle: bool = shot != null and shot.global_position.distance_to(origin) < 0.001
	var along_barrel: bool = shot != null and (shot.get("direction") as Vector3).distance_to(forward) < 0.001
	print("SHOT_AT_CURRENT_MUZZLE=", starts_at_muzzle, " BARREL_DIRECTION=", along_barrel)
	if not starts_at_muzzle or not along_barrel:
		failures += 1
	print("GUN_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
