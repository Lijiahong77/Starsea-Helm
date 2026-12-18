extends SceneTree
## Controlled combat: advance actual factory instances (including a released drone)
## at fixed physics steps. No automatic gunfire can shorten the sample.
const DT := 1.0 / 60.0
const SECONDS := 24
var failures := 0
var shots := {}
var drone: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func on_shot(_shot: Node3D, enemy: Node3D) -> void:
	shots[enemy] = int(shots.get(enemy, 0)) + 1

func run() -> void:
	var game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	await process_frame
	if not game.has_method("_start_trial_battle"): quit(1); return
	game.trial_auto_enabled = false
	game._start_trial_battle()
	if game._battle_state != "active": quit(1); return
	var factory = game.enemy_factory
	factory.projectile_spawned.connect(on_shot)
	factory.drone_spawned.connect(func(e): drone = e)
	var parent = game.get_node("Interceptors")
	var spawn := Vector3(10, 14, 78) # Already inside the armored holding distance.
	var carrier = factory.spawn_enemy("drone_carrier", spawn, parent)
	for tick in 2400:
		carrier._physics_process(DT)
		if drone != null: break
	if drone == null: print("FAIL no timed release"); quit(1); return
	var actors := {"released": drone, "drone_carrier": carrier}
	for kind in ["interceptor", "bomber", "armored", "jammer"]:
		actors[kind] = factory.spawn_enemy(kind, spawn, parent)
	for kind in actors:
		var enemy = actors[kind]
		var moving_windows := 0
		var starts := 0
		var was_moving := false
		var moving_shots := 0
		var travel := 0.0
		for sec in SECONDS:
			var path := 0.0
			for tick in 60:
				var before: Vector3 = enemy.global_position
				var count: int = shots.get(enemy, 0)
				enemy._physics_process(DT)
				var step := before.distance_to(enemy.global_position)
				var moving := step > 0.005
				if moving and not was_moving: starts += 1
				if moving: moving_shots += int(shots.get(enemy, 0)) - count
				was_moving = moving
				path += step
			travel += path
			if path > 1.0: moving_windows += 1
		print("UNHIT %s windows=%d/%d starts=%d travel=%.2f shots=%d moving_shots=%d" % [kind, moving_windows, SECONDS, starts, travel, shots.get(enemy, 0), moving_shots])
		if kind == "armored":
			check(starts >= 2 and moving_windows > 0 and moving_windows < SECONDS / 2, "armored repeatedly repositions between long holds")
			check(moving_shots > 0, "armored fires through real muzzle during traverse")
		else:
			check(moving_windows >= SECONDS - 1, str(kind) + " normally mobile")
		if kind == "drone_carrier": check(enemy.launched == enemy.launch_limit, "carrier releases to limit while orbiting")
		else: check(int(shots.get(enemy, 0)) > 0, str(kind) + " fires from flight")
	# Frequent sublethal impacts on fresh actors; the first second is inside the heavy's normal halt.
	for kind in actors:
		var enemy = actors[kind]
		if kind == "armored": enemy = factory.spawn_enemy(kind, spawn, parent)
		var start: Vector3 = enemy.global_position
		var total := 0.0
		var responses := 0
		for tick in 720:
			var before: Vector3 = enemy.global_position
			if tick % 12 == 0:
				var active: bool = enemy.hit_reaction.active
				enemy.take_trial_damage(0.1)
				if not active and enemy.hit_reaction.active: responses += 1
			enemy._physics_process(DT)
			total += before.distance_to(enemy.global_position)
			if kind == "armored" and tick == 59:
				check(start.distance_to(enemy.global_position) > 2.0, "shield hits produce actual early displacement, not just roll")
		print("HIT %s responses=%d travel=%.2f" % [kind, responses, total])
		check(responses >= 2 and responses < 6 and total > 10.0, str(kind) + " repeated hits allow recovery and flight")
	game.queue_free()
	await process_frame
	print("MANEUVER failures=", failures)
	quit(failures)
