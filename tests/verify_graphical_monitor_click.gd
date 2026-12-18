extends SceneTree
## 图形环境，通过真实鼠标事件测试四块物理屏的点选与选炮。
var failures := 0
func _initialize() -> void:
	_run.call_deferred()

func click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	if button == MOUSE_BUTTON_LEFT:
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		Input.parse_input_event(motion)
		await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.global_position = pos
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	for item in [["Screen_Port", 1], ["Screen_Fore", 7], ["Screen_Dorsal", 3], ["Screen_Starboard", 2]]:
		scene._set_view(0)
		var screen: Node3D = scene.get_node("Ship").find_child(item[0], true, false)
		scene.camera.look_at(screen.global_position, Vector3.UP)
		await process_frame
		var p: Vector2 = scene.camera.unproject_position(screen.global_position)
		await click(p, MOUSE_BUTTON_MIDDLE)
		await click(p)
		if item[1] != 7:
			var menu: Control = scene._monitor_menu
			await process_frame
			var button := menu.find_child("Slot0", true, false) as Button
			if not menu.visible or button == null:
				print("FAIL menu missing ", item[0])
				failures += 1
				continue
			await click(button.get_global_rect().get_center())
		var ok: bool = scene._view_index == item[1] and not scene._ui_mode
		print("SCREEN_CLICK ", item[0], " target=", scene._view_index, " ok=", ok)
		if not ok:
			failures += 1
	print("GRAPHICAL_MONITOR_CLICK_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
