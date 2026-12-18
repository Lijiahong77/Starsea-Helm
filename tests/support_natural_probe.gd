extends SceneTree
var jammer_shots := 0
var drone_count := 0
var jammer_hits := 0
func jam(_key: String) -> void:
	jammer_hits += 1
func shot(_s: Node3D, e: Node3D) -> void:
	if e.get_meta("enemy_kind") == "jammer": jammer_shots += 1
func drone(_e: Node3D) -> void:
	drone_count += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.trial_auto_enabled = false
	game.progression.wave_index = 6
	game.enemy_factory.projectile_spawned.connect(shot)
	game.enemy_factory.drone_spawned.connect(drone)
	game.enemy_factory.jammer_hit.connect(jam)
	game._start_trial_battle()
	for key in game._turret_health: game._turret_health[key] = 999999.0
	for i in range(1200):
		await physics_frame
	var result := jammer_shots > 0 and jammer_hits > 0 and drone_count == int(game.progression.support_trial.carrier_drone_limit)
	print("NATURAL support jammer_shots=", jammer_shots, " hits=", jammer_hits, " drones=", drone_count, " active=", game._alive.size())
	game._end_trial_battle("loss")
	var cleared: bool = game._alive.is_empty() and game.get_node("Interceptors").get_child_count() == 0
	print("LOSS cleanup=", cleared)
	game.queue_free()
	await process_frame
	quit(0 if result and cleared else 1)
