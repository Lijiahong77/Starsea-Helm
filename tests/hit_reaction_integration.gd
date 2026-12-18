extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.trial_auto_enabled = false
	game._start_trial_battle()
	var container: Node3D = game.get_node("Interceptors")
	var factory = game.enemy_factory
	var shot = load("res://scripts/combat/trial_projectile.gd").new()
	shot.damage = 1.0
	for kind in ["interceptor", "bomber", "armored", "jammer", "drone_carrier"]:
		var p := Vector3(15, 20, 150)
		var hit = factory.spawn_enemy(kind, p, container)
		var control = factory.spawn_enemy(kind, p, container)
		hit.set_physics_process(false)
		control.set_physics_process(false)
		hit.apply_interference(1.0, 0.8, 0.7)
		check(not hit.hit_reaction.active, kind + " interference alone does not trigger")
		control.apply_interference(1.0, 0.8, 0.7)
		var before: Vector3 = hit.global_position
		shot.armor_multiplier = 0.85 if kind == "armored" else -1.0
		shot.damage = 0.0
		shot._apply_damage(hit)
		check(not hit.hit_reaction.active, kind + " zero damage does not trigger")
		shot.damage = 1.0
		shot._apply_damage(hit)
		var damage_seen: bool = hit.shield_hp < hit.shield_max if kind == "armored" else hit.hp < hit.max_hp
		check(damage_seen and hit.hit_reaction.active and hit.global_position == before, kind + " damaging projectile triggers without teleport")
		for i in range(30):
			hit._physics_process(1.0 / 60.0)
			control._physics_process(1.0 / 60.0)
		var different: bool = hit.global_position.distance_to(control.global_position) > 0.01
		if kind == "armored":
			different = different or not hit.visual.global_basis.is_equal_approx(control.visual.global_basis)
		check(different, kind + " movement or posture differs from undamaged control")
		var remaining: float = hit.hit_reaction.remaining
		shot._apply_damage(hit)
		check(is_equal_approx(remaining, hit.hit_reaction.remaining), kind + " repeated hit does not reset reaction")
		for i in range(190): hit._physics_process(1.0 / 60.0)
		check(not hit.hit_reaction.active, kind + " recovers")
		shot._apply_damage(hit)
		check(not hit.hit_reaction.active, kind + " cooldown suppresses immediate retrigger")
		for i in range(250): hit._physics_process(1.0 / 60.0)
		shot._apply_damage(hit)
		check(hit.hit_reaction.active, kind + " can react after cooldown")
		hit.queue_free()
		control.queue_free()
	var doomed = factory.spawn_enemy("armored", Vector3(2000, 20, 150), container)
	doomed.set_physics_process(false)
	# Isolate hull-only zero and lethal damage after a real shield break.
	doomed.take_trial_damage(doomed.shield_hp)
	doomed.hit_reaction.tick(10.0)
	shot.armor_multiplier = 0.0
	shot._apply_damage(doomed)
	check(not doomed.hit_reaction.active and is_equal_approx(doomed.hp, doomed.max_hp), "zero effective armor damage does not trigger")
	shot.armor_multiplier = 1.0
	shot.damage = 99999.0
	shot._apply_damage(doomed)
	check(not doomed.hit_reaction.active and doomed.is_queued_for_deletion(), "lethal damage does not trigger")
	var carrier = factory.spawn_enemy("drone_carrier", Vector3(0, 15, -65), container)
	carrier.set_physics_process(false)
	for tick in 240:
		carrier._physics_process(1.0 / 60.0)
		if carrier.launched > 0: break
	var drone: Node3D = null
	for enemy in container.get_children():
		if enemy.has_meta("drone_surrogate"): drone = enemy
	check(drone != null, "carrier releases surrogate in active battle")
	if drone != null:
		drone.set_physics_process(false)
		shot.damage = 1.0
		shot.armor_multiplier = -1.0
		shot._apply_damage(drone)
		check(drone.hit_reaction.active, "released surrogate reacts as interceptor")
	shot.free()
	game.queue_free()
	await process_frame
	quit(failures)
