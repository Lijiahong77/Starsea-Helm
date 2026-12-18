extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await process_frame
	var enemy = game.enemy_factory.spawn_enemy("armored", Vector3(800, 800, 800), game.get_node("Interceptors"))
	if enemy == null:
		print("FAIL armored spawn")
		quit(1)
		return
	enemy.set_physics_process(false)
	var original_hp: float = enemy.hp
	enemy.take_trial_damage(10.0)
	check(is_equal_approx(enemy.hp, original_hp), "armored shield absorbs first hit")
	game.queue_free()
	await process_frame
	print("SHIELD failures=", failures)
	quit(failures)
