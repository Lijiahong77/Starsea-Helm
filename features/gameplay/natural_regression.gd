extends SceneTree
var shots := 0
var hits := 0
func _initialize() -> void:
	run.call_deferred()
func count_shot(_s: Node3D, _e: Node3D) -> void:
	shots += 1
func count_hit(_key: String, _amount: float) -> void:
	hits += 1
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	if not game.has_method("_restart_playable"):
		quit(1)
		return
	game.trial_main_hp = 100000.0
	game.trial_sub_hp = 100000.0
	root.add_child(game)
	await physics_frame
	game.enemy_factory.projectile_spawned.connect(count_shot)
	game.enemy_factory.turret_hit.connect(count_hit)
	for wave in range(1, 3):
		game._start_trial_battle()
		var frames := 0
		while game._battle_state == "active" and frames < 18000:
			await physics_frame
			frames += 1
		print("WAVE ", wave, " state=", game._battle_state, " frames=", frames, " kills=", game._destroyed_count, " shots=", shots, " hits=", hits)
		if game._battle_state != "preparing" or game.progression.cleared_total != wave:
			game.queue_free()
			quit(1)
			return
	game.queue_free()
	await process_frame
	print("RESULT natural_two_wave_clear PASS")
	quit()
