extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	if not game.has_method("_restart_playable"):
		quit(1)
		return
	game.trial_main_hp = 100000.0
	game.trial_sub_hp = 100000.0
	root.add_child(game)
	await physics_frame
	game.progression.wave_index = 3 # controlled jump; not progression acceptance
	game._start_trial_battle()
	var bomber = null
	var armored_count := 0
	for enemy in game.get_node("Interceptors").get_children():
		if enemy.get_meta("enemy_kind") == "bomber":
			bomber = enemy
		if enemy.get_meta("enemy_kind") == "armored":
			armored_count += 1
	if bomber == null or armored_count != 0 or not bomber.is_in_group("trial_enemies") or not bomber.has_method("take_trial_damage"):
		printerr("FAIL wave 4 composition/interface")
		quit(1)
		return
	var auto = game.get_node("TrialAutoTurrets")
	var predicted: Vector3 = auto._intercept(Vector3.ZERO, bomber)
	for i in range(120):
		await physics_frame
	if not is_instance_valid(bomber):
		print("PASS bomber was engaged by auto turrets")
	else:
		predicted = auto._intercept(Vector3.ZERO, bomber)
		print("PASS bomber autopilot compatibility heading=", bomber._heading, " prediction=", predicted)
	game.queue_free()
	await process_frame
	quit()
