extends SceneTree
var failures := 0
func check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func event(button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	Input.parse_input_event(e)
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	game.progression.crisis_cleared = 2 # Controlled unlock, not a natural clear.
	game._equip_model("port", 0, "rapid")
	game._start_trial_battle()
	game._select_sector("port", 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	event(MOUSE_BUTTON_RIGHT)
	await process_frame
	var a = game.loadout_bridge.slots.port_0.adapter
	a.sync_joints()
	var pose: Dictionary = a.muzzle_pose(0)
	event(MOUSE_BUTTON_LEFT)
	await process_frame
	var shots = game.get_node("TrialProjectiles").get_children()
	check(shots.size() == 1, "real input emits exactly one shot")
	if shots.size() == 1:
		var displacement: Vector3 = shots[0].global_position - pose.position
		var lateral: Vector3 = displacement - shots[0].direction * displacement.dot(shots[0].direction)
		print("distance from muzzle ray=", lateral.length(), " direction dot=", shots[0].direction.dot(pose.direction))
		check(lateral.length() < 0.01 and displacement.dot(shots[0].direction) >= 0.0 and shots[0].direction.dot(pose.direction) > 0.999, "manual shot follows model muzzle")
	game.queue_free()
	await process_frame
	print("NEW_FULL_MANUAL failures=", failures)
	quit(failures)
