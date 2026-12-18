extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var g = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g._equip_model("port", 0, "rapid")
	var locked: bool = g.loadout.port[0] == "point_defense" and g.progression.equipped("port") == "flak"
	g.progression.start_wave()
	g.progression.clear_wave()
	g._equip_model("port", 0, "rapid")
	locked = locked and g.loadout.port[0] == "point_defense"
	g.progression.start_wave()
	g.progression.clear_wave()
	g._equip_model("port", 0, "rapid")
	var unlocked: bool = g.loadout.port[0] == "rapid" and g.progression.equipped("port") == "gatling"
	g._equip_model("port", 0, "")
	var removed: bool = g.loadout.port[0] == "" and g.progression.equipped("port") == ""
	print("progression locked=", locked, " unlocked=", unlocked, " removed=", removed)
	g.queue_free()
	await process_frame
	quit(0 if locked and unlocked and removed else 1)
