extends SceneTree
## 图形会话注入真实鼠标事件，验证接管、旋转、发射和松开接管。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var failures := 0
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	await process_frame
	var control: bool = scene.get("_main_control")
	var crosshair: bool = scene.get_node("Overlay/Crosshair").visible
	print("RIGHT_CLICK_CONTROL=", control, " CROSSHAIR=", crosshair)
	if not control or not crosshair:
		failures += 1
	var before: Vector3 = scene.main_muzzle.global_basis.y.normalized()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-40, -20)
	Input.parse_input_event(motion)
	await process_frame
	var after: Vector3 = scene.main_muzzle.global_basis.y.normalized()
	var camera_forward: Vector3 = -scene.camera.global_basis.z.normalized()
	var aligned := after.dot(camera_forward) > 0.999
	print("MOUSE_CHANGED_BARREL=", before.distance_to(after) > 0.01, " PARALLEL_TO_VIEW=", aligned)
	if before.distance_to(after) <= 0.01 or not aligned:
		failures += 1
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	Input.parse_input_event(left)
	await process_frame
	var shots := scene.get_node("TrialProjectiles").get_children()
	var fired := shots.size() == 1
	print("LEFT_CLICK_FIRED=", fired)
	if not fired:
		failures += 1
	Input.parse_input_event(right)
	await process_frame
	var released: bool = not scene.get("_main_control") and not scene.get_node("Overlay/Crosshair").visible
	print("RIGHT_CLICK_RELEASED=", released)
	if not released:
		failures += 1
	print("GRAPHICAL_INPUT_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
