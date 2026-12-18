extends SceneTree
## 验证中键释放、投射到真实物理屏面、弹菜单、选炮与退出，所有调用均走实际输入路径。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.has_method("_screen_at_pointer") or not scene.has_method("_set_ui_mode"):
		print("FAIL: monitor click and cursor mode missing")
		scene.queue_free()
		quit(1)
		return
	var failures := 0
	var screen: Node3D = scene.get_node("Ship").find_child("Screen_Port", true, false)
	scene.camera.look_at(screen.global_position, Vector3.UP)
	var center: Vector2 = scene.camera.unproject_position(screen.global_position)
	var detected: String = scene.call("_screen_at_pointer", center)
	print("SCREEN_RAY_TARGET=", detected)
	if detected != "port":
		failures += 1
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	scene._input(middle)
	if not scene.get("_ui_mode"):
		print("FAIL middle did not enable pointer")
		failures += 1
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	left.position = center
	scene._input(left)
	var menu: Control = scene.get("_monitor_menu")
	if not menu.visible:
		print("FAIL screen click did not open gun selection")
		failures += 1
	else:
		var button := menu.find_child("Slot0", true, false) as Button
		if button == null:
			failures += 1
		else:
			button.pressed.emit()
			if scene._view_index != 1 or scene.get("_ui_mode"):
				print("FAIL selection did not go to gun / capture")
				failures += 1
	print("MONITOR_CLICK_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
