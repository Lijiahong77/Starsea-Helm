extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var g = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	var ok := true
	for sector in ["port", "starboard", "dorsal"]:
		var k: String = sector + "_0"
		ok = ok and g.loadout[sector][0] == "point_defense" and not g.loadout_bridge.config(k).is_empty() and g.loadout_bridge.slots[k].adapter.model_id == "point_defense"
	print(("PASS " if ok else "FAIL ") + "initial flak presentation and configuration")
	g.queue_free()
	await process_frame
	quit(0 if ok else 1)
