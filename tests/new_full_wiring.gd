extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var bridge = game.get_node_or_null("LoadoutBridge")
	var auto = game.get_node_or_null("TrialAutoTurrets")
	var ui = game.get_node_or_null("Overlay/LoadoutUI")
	var ok: bool = bridge != null and auto != null and ui != null and auto.get_script().resource_path == "res://features/gameplay/auto_lead.gd"
	if not ok:
		printerr("FAIL integrated loadout UI, bridge, and replacement auto node")
	else:
		print("PASS integrated loadout UI, bridge, and replacement auto node")
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
