extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.has_method("set_tactical_trial_override"):
		print("TACTICAL_RED: playable has no configuration-driven wave entry")
		scene.queue_free()
		quit(1)
		return
	scene.set_tactical_trial_override("crossfire")
	scene._start_trial_battle()
	var enemies: Array = scene.get_node("Interceptors").get_children()
	var pass_test: bool = enemies.size() == 3 and enemies[0].get_meta("spawn_direction", "") == "port" and enemies[2].get_meta("spawn_direction", "") == "starboard"
	print("TACTICAL_CONFIG_REAL_SPAWN=", pass_test, " count=", enemies.size())
	scene.queue_free()
	quit(0 if pass_test else 1)
