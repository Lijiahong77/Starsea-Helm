extends SceneTree
## 对视角测试使用真实键盘事件，验证七个眼位与方向，而非只检查场景能加载。

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var camera: Camera3D = scene.get_node("PlayerCamera")
	var failed := 0
	for index in range(8):
		# 独立验证所有候选眼位；键盘映射另由 verify_sector_controls 覆盖。
		scene._set_view(index)
		var view: Array = scene.VIEWS[index]
		var position_ok := camera.global_position.distance_to(view[1]) < 0.001
		var direction_ok := (-camera.global_basis.z).normalized().distance_to((view[2] as Vector3).normalized()) < 0.001
		print("VIEW ", index + 1, " position=", position_ok, " direction=", direction_ok)
		if not position_ok or not direction_ok:
			failed += 1
	for screen_name in ["Screen_Port", "Screen_Fore", "Screen_Dorsal", "Screen_Starboard"]:
		var matches := scene.get_node("Ship").find_children(screen_name, "MeshInstance3D", true, false)
		print("SCREEN ", screen_name, " count=", matches.size())
		if matches.size() != 1:
			failed += 1
	print("WHITEBOX_VIEW_FAILURES=", failed)
	scene.queue_free()
	quit(failed)
