extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var g = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	g.trial_auto_enabled = false
	root.add_child(g)
	await process_frame
	g.progression.crisis_cleared = 2 # Controlled unlock.
	g._equip_model("port", 0, "rapid")
	g._start_trial_battle()
	var t = g.get_node("Interceptors").get_child(0)
	var a = g.loadout_bridge.slots.port_0.adapter
	a.sync_joints()
	var p: Vector3 = a.muzzle_pose(0).position
	t.global_position = p + Vector3(-70, 0, 0)
	t._heading = Vector3(0, 0, -1)
	t.speed = 35.0
	var auto = g.get_node("TrialAutoTurrets")
	var fired: bool = auto._fire_at("port_0", t)
	var shots = g.get_node("TrialProjectiles").get_children()
	var ok: bool = fired and shots.size() == 1 and shots[0].direction.z < -0.06
	print(("PASS " if ok else "FAIL ") + "automatic shot leads moving target")
	g.queue_free()
	await process_frame
	quit(0 if ok else 1)
