extends SceneTree
const UI = preload("res://features/loadout/loadout_ui.gd")
const BRIDGE = preload("res://features/loadout/loadout_bridge.gd")
var failures := 0
var bridge: Node
var ui: Control
var loadout := {"port": ["", ""], "starboard": ["", ""], "dorsal": ["", ""]}
func _initialize() -> void:
	_run.call_deferred()
func _equip(sector: String, index: int, id: String) -> void:
	var variant: String = {"point_defense": "flak", "rapid": "gatling", "lance": "lance"}.get(id, "")
	if bridge.install(sector, index, id, variant):
		loadout[sector][index] = id
		ui.set_loadout(loadout)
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
func _run() -> void:
	var scene = (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	bridge = BRIDGE.new()
	scene.add_child(bridge)
	if not bridge.setup(scene.get_node("Ship")):
		quit(1)
		return
	ui = UI.new()
	scene.get_node("Overlay").add_child(ui)
	ui.equip_requested.connect(_equip)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.open_refit(loadout)
	await create_timer(0.2).timeout
	await click(ui.find_child("Slot_port_1", true, false))
	await click(ui.find_child("Model_rapid", true, false))
	if loadout.port[1] != "rapid":
		failures += 1
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("D:/hermes/profiles/gamedev-master/cache/scratch/new_loadout_ui.png")
	await click(ui.find_child("Model_heavy", true, false))
	if loadout.port[1] != "heavy" or not bridge.config("port_1").is_empty():
		failures += 1
	# Focus + real GUI key events, not direct signal invocation.
	var model_button: Button = ui.find_child("Model_lance", true, false)
	model_button.grab_focus()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	if loadout.port[1] != "lance":
		failures += 1
	ui.close_refit()
	var cam := Camera3D.new()
	scene.add_child(cam)
	var a = bridge.slots["port_1"].adapter
	cam.global_position = a.original_base.global_position + Vector3(-7, 5, 8)
	cam.look_at(a.original_base.global_position, Vector3.UP)
	cam.current = true
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("D:/hermes/profiles/gamedev-master/cache/scratch/new_loadout_installed.png")
	print("NEW_LOADOUT_UI mouse_keyboard_install_replacement failures=", failures)
	scene.queue_free()
	quit(failures)
