extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var g = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.progression.crisis_cleared = 2
	g._equip_model("port", 0, "rapid")
	g._start_trial_battle()
	var expected: float = g.loadout_bridge.config("port_0").hp
	var ok: bool = is_equal_approx(g._turret_health.port_0, expected)
	print("variant HP expected=", expected, " actual=", g._turret_health.port_0, " pass=", ok)
	g.queue_free()
	await process_frame
	quit(0 if ok else 1)
