extends SceneTree
## 默认耐久、无手动输入的自动战斗观察：不强制击杀，不判难度好坏。
var shots := 0
var hits := 0
func _initialize() -> void:
	run.call_deferred()
func count_shot(_shot: Node3D, _enemy: Node3D) -> void:
	shots += 1
func count_hit(_key: String, _damage: float) -> void:
	hits += 1
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.enemy_factory.projectile_spawned.connect(count_shot)
	game.enemy_factory.turret_hit.connect(count_hit)
	for wave in range(1, 3):
		game._start_trial_battle()
		var frames := 0
		while game._battle_state == "active" and frames < 12000:
			await physics_frame
			frames += 1
		print("DEFAULT_NATURAL wave=", wave, " state=", game._battle_state, " frames=", frames, " defeated=",game._destroyed_count," enemy_shots=", shots, " enemy_hits=", hits, " hp=", game._turret_health)
		if game._battle_state != "preparing":
			break
	var ok: bool = shots > 0 and hits > 0
	print("DEFAULT_NATURAL_OBSERVATION=", "PASS" if ok else "NO_ENEMY_HIT_OBSERVED")
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
