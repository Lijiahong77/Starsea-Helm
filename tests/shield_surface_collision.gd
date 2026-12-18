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
	game._start_trial_battle()
	game._remove_enemies()
	var enemy = game.enemy_factory.spawn_enemy("armored", Vector3(0, 300, 0), game.get_node("Interceptors"))
	enemy.set_physics_process(false)
	enemy.visual.rotation = Vector3(0.3, 0.7, 0.2)
	var shield: MeshInstance3D = enemy.shield_visual
	var radius: float = shield.mesh.radius
	var xf: Transform3D = shield.global_transform
	var start: Vector3 = xf * Vector3(0, 0, radius + 15.0)
	var expected: Vector3 = xf * Vector3(0, 0, radius)
	var finish: Vector3 = xf * Vector3(0, 0, -radius - 15.0)
	var shot = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(shot)
	shot.set_physics_process(false)
	shot.global_position = start
	shot.direction = (finish - start).normalized()
	shot.speed = start.distance_to(finish)
	shot._physics_process(1.0)
	check(shot.is_queued_for_deletion() and is_equal_approx(enemy.shield_hp, 50.0), "real shot damages active shield")
	check(shot.global_position.distance_to(expected) < 0.01, "impact on transformed visible shield surface")
	# Test finite swept geometry with a scaled parent, including an oblique edge.
	enemy.scale = Vector3(1.3, 0.8, 1.1)
	xf = shield.global_transform
	var edge := Vector3(radius * 0.8, 0, radius * 0.6)
	var edge_start: Vector3 = xf * (edge + Vector3(0, 0, 20))
	var edge_end: Vector3 = xf * (edge - Vector3(0, 0, 20))
	var edge_t: float = enemy.shield_segment_hit(edge_start, edge_end)
	check(edge_t >= 0.0 and (edge_start.lerp(edge_end, edge_t)).distance_to(xf * edge) < 0.01, "scaled rotated edge entry")
	check(enemy.shield_segment_hit(xf * Vector3(radius * 1.01, 0, 20), xf * Vector3(radius * 1.01, 0, -20)) < 0.0, "outside silhouette misses despite body sphere")
	check(enemy.shield_segment_hit(xf * Vector3.ZERO, xf * Vector3.ZERO) == 0.0, "stationary inside starts at contact")
	check(enemy.shield_segment_hit(xf * Vector3(radius * 2, 0, 0), xf * Vector3(radius * 2, 0, 0)) < 0.0, "stationary outside misses")
	var inside = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(inside)
	inside.set_physics_process(false)
	inside.global_position = xf * Vector3.ZERO
	inside.speed = 0.0
	inside._physics_process(0.1)
	check(inside.is_queued_for_deletion() and is_equal_approx(enemy.shield_hp, 40.0), "stationary real shot inside damages shield")
	# A ray outside the shield must not hit the old larger spherical body.
	var miss = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(miss)
	miss.set_physics_process(false)
	miss.global_position = xf * Vector3(radius * 1.1, 0, 20)
	var miss_end: Vector3 = xf * Vector3(radius * 1.1, 0, -20)
	miss.direction = (miss_end - miss.global_position).normalized()
	miss.speed = miss.global_position.distance_to(miss_end)
	miss._physics_process(1.0)
	check(not miss.is_queued_for_deletion() and is_equal_approx(enemy.shield_hp, 40.0), "real high-speed shot outside shield misses")
	# With no shield, the old expanded spherical hull is restored.
	enemy.shield_hp = 0.0
	var body = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(body)
	body.set_physics_process(false)
	body.global_position = enemy.global_position + Vector3(0, 0, 30)
	body.direction = Vector3.FORWARD
	body.speed = 60.0
	var hp: float = enemy.hp
	body._physics_process(1.0)
	check(body.is_queued_for_deletion() and enemy.hp < hp and absf(body.global_position.z - (enemy.global_position.z + enemy.hit_radius + body.hit_radius)) < 0.01, "broken shield restores body entry")
	# Overlapping candidates: the larger rear shield surface precedes the
	# smaller, closer-center unshielded sphere along this segment.
	enemy.shield_hp = 40.0
	enemy.scale = Vector3.ONE
	enemy.visual.rotation = Vector3.ZERO
	var front = game.enemy_factory.spawn_enemy("bomber", enemy.global_position + Vector3(0, 0, 3), game.get_node("Interceptors"))
	front.set_physics_process(false)
	front.hit_radius = 1.0
	var front_hp: float = front.hp
	var race = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(race)
	race.set_physics_process(false)
	race.global_position = enemy.global_position + Vector3(0, 0, 40)
	race.direction = Vector3.FORWARD
	race.speed = 80.0
	race._physics_process(1.0)
	check(race.is_queued_for_deletion() and is_equal_approx(front.hp, front_hp) and is_equal_approx(enemy.shield_hp, 30.0), "earliest shield wins over closer-center enemy")
	front.global_position = enemy.global_position + Vector3(0, 0, 20)
	var race2 = preload("res://scripts/combat/trial_projectile.gd").new()
	game.get_node("TrialProjectiles").add_child(race2)
	race2.set_physics_process(false)
	race2.global_position = enemy.global_position + Vector3(0, 0, 40)
	race2.direction = Vector3.FORWARD
	race2.speed = 80.0
	race2._physics_process(1.0)
	check(race2.is_queued_for_deletion() and front.hp < front_hp and is_equal_approx(enemy.shield_hp, 30.0), "nearer body wins before shield")
	# A translated shield uses its current transform on the next sweep.
	enemy.global_position += Vector3(20, 0, 0)
	var moved_xf: Transform3D = shield.global_transform
	var moved_start: Vector3 = moved_xf * Vector3(0, 0, radius + 10)
	var moved_end: Vector3 = moved_xf * Vector3(0, 0, -radius - 10)
	var moved_t: float = enemy.shield_segment_hit(moved_start, moved_end)
	check(moved_t >= 0.0 and moved_start.lerp(moved_end, moved_t).distance_to(moved_xf * Vector3(0, 0, radius)) < 0.01, "moved shield uses current transform")
	game.queue_free()
	await process_frame
	print("SHIELD_SURFACE failures=", failures)
	quit(failures)
