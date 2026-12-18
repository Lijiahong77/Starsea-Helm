extends SceneTree
## 与正式 Enemy 类相同初值/步长采样隔离版轨迹；比较由外层工具执行。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var result := {}
	for entry in [["front", "FrontInterceptor", Vector3(0, 5, -78)], ["port", "PortInterceptor", Vector3(-78, 5, 0)], ["upper", "UpperInterceptor", Vector3(0, 38, -70)]]:
		var rig = scene.get_node("Interceptors/" + entry[1])
		rig.set_physics_process(false)
		rig.global_position = entry[2]
		rig._engaged = false
		var samples := []
		for tick in range(140):
			rig.advance(0.1)
			if tick in [0, 15, 60, 119, 139]:
				var p: Vector3 = rig.global_position
				samples.append([p.x, p.y, p.z])
		result[entry[0]] = samples
	print("TRIAL_PATH_SAMPLES=", JSON.stringify(result))
	scene.queue_free()
	await process_frame
	quit()
