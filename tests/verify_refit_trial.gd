extends SceneTree

var failures := 0
var changes: Array = []
var closes := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		print("FAIL: ", message)

func _initialize() -> void:
	_run.call_deferred()

func mouse_click(button: Control) -> void:
	var position := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = position
		event.global_position = position
		Input.parse_input_event(event)
		await process_frame

func key_press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func _run() -> void:
	if not FileAccess.file_exists("res://scripts/loadout/refit_trial.gd"):
		check(false, "refit component exists")
		quit(1)
		return
	var script = load("res://scripts/loadout/refit_trial.gd")
	if script == null:
		check(false, "component loads")
		quit(1)
		return
	var ui = script.new()
	root.add_child(ui)
	ui.loadout_changed.connect(func(sector: String, index: int, gun_type: String): changes.append([sector, index, gun_type]))
	ui.closed.connect(func(): closes += 1)
	var original := {"port": ["速射炮", ""], "starboard": ["速射炮", ""], "dorsal": ["速射炮", ""]}
	ui.open_refit(original)
	await process_frame
	await process_frame
	check(ui.visible, "open displays UI")
	var slot = ui.find_child("Slot_port_1", true, false)
	var heavy = ui.find_child("InstallHeavy", true, false)
	var rapid = ui.find_child("InstallRapid", true, false)
	var remove = ui.find_child("RemoveGun", true, false)
	var back = ui.find_child("Back", true, false)
	check(slot != null and heavy != null and rapid != null and remove != null and back != null, "required buttons exist")
	if slot == null or heavy == null or rapid == null or remove == null or back == null:
		ui.queue_free()
		quit(1)
		return
	await mouse_click(slot)
	await mouse_click(heavy)
	check(changes == [["port", 1, "重炮"]], "mouse slot and heavy button emit correct change")
	check(original.port == ["速射炮", ""], "input array is copied")
	check("重炮" in slot.text, "slot label reflects installation")
	await mouse_click(remove)
	check(changes.back() == ["port", 1, ""], "mouse remove emits empty string")
	await mouse_click(rapid)
	check(changes.back() == ["port", 1, "速射炮"], "mouse rapid button emits correct change")
	check("速射炮" in slot.text, "slot label reflects rapid gun")
	await mouse_click(back)
	check(closes == 1 and not ui.visible, "mouse back hides UI and emits closed")
	ui.open_refit(original)
	await process_frame
	await process_frame
	check("未安装" in slot.text, "reopening copies fresh loadout")
	check(get_root().gui_get_focus_owner() != null, "open establishes keyboard focus")
	var before = get_root().gui_get_focus_owner()
	await key_press(KEY_TAB)
	check(get_root().gui_get_focus_owner() != before, "Tab advances focus")
	rapid.grab_focus()
	await key_press(KEY_ENTER)
	check(changes.back() == ["port", 0, "速射炮"], "Enter activates focused button")
	ui.close_refit()
	check(closes == 2 and not ui.visible, "close_refit emits closed and hides UI")
	ui.queue_free()
	await process_frame
	print("REFIT_FAILURES=", failures)
	quit(1 if failures else 0)
