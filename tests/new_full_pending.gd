extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var g = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g._equip_model("port", 0, "heavy")
	var ok: bool = g.loadout.port[0] == "heavy" and not g._turret_health.has("port_0") and g.progression.equipped("port").is_empty()
	print("pending model is visual only without hitpoints or combat slot: ", ok)
	g.queue_free()
	await process_frame
	quit(0 if ok else 1)
