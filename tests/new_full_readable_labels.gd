extends SceneTree
## 装配与舰外视角中的玩家文字必须可读且明确待定型号不可战斗。
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._open_refit()
	var ui: Control = game._refit
	var slot_text: String = ui.slot_buttons["port"][0].text
	var selection: String = ui.selection.text
	print("UI_SLOT=",slot_text," UI_SELECTION=",selection)
	var ok := "左舷" in slot_text and "点防" in slot_text and "左舷" in selection and not "point_defense" in slot_text
	game._refit.close_refit()
	game._select_sector("port", 0)
	print("HUD=", game.instructions.text.replace("\n"," | "))
	ok = ok and "点防" in game.instructions.text and not "point_defense" in game.instructions.text
	print("READABLE_LOADOUT_FAILURES=",0 if ok else 1)
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
