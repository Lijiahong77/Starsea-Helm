extends SceneTree
## 图形环境验证 B 打开改装、鼠标装第二门、返回后 Q/E 选中该炮。
var failures := 0
func _initialize() -> void:
	_run.call_deferred()

func click(button: Control) -> void:
	var pos := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await process_frame

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	await key(KEY_B)
	await process_frame
	var ui: Control = scene.get("_refit")
	var open_ok: bool = ui.visible and scene.get("_ui_mode") and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	print("REFIT_OPEN_POINTER=", open_ok)
	if not open_ok:
		failures += 1
	await click(ui.find_child("Slot_port_1", true, false))
	await click(ui.find_child("InstallHeavy", true, false))
	var installed: bool = scene.loadout["port"][1] == "重炮"
	print("MOUSE_INSTALL_SECOND=", installed)
	if not installed:
		failures += 1
	await click(ui.find_child("Back", true, false))
	var closed: bool = not ui.visible and not scene.get("_ui_mode")
	if not closed:
		failures += 1
	await key(KEY_2)
	await key(KEY_E)
	var selected: bool = scene._view_index == 4 and scene.loadout["port"][1] == "重炮"
	print("CLOSED=", closed, " KEYBOARD_SELECTS_INSTALLED=", selected, " NO_SHOTS=", scene.get_node("TrialProjectiles").get_child_count() == 0)
	if not selected or scene.get_node("TrialProjectiles").get_child_count() != 0:
		failures += 1
	await key(KEY_SPACE)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	scene._input(left)
	var installed_fires: bool = scene._battle_state == "active" and scene._main_control and scene.get_node("TrialProjectiles").get_child_count() > 0
	print("INSTALLED_SLOT_FIRES_AFTER_START=", installed_fires)
	if not installed_fires:
		failures += 1
	print("INTEGRATED_REFIT_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
