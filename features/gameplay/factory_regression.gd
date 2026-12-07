extends SceneTree
const FACTORY = preload("res://features/gameplay/factory.gd")
# Isolate the emitter from ship setup: this particular stationary target is covered.
class StationCoverage extends Node3D:
	func can_counter_from(_enemy: Node3D, point: Vector3) -> bool:
		return point.distance_to(Vector3(0, 0, 60)) < 1.0
	func counter_waypoints(_enemy: Node3D) -> Array[Vector3]:
		return [Vector3(0, 0, 60)]

var factory: Node3D
var target_pos := Vector3.ZERO
var enabled := true
var hits := 0
var spawned: Array = []
var failures := 0

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func target(_origin: Vector3, key: String) -> Dictionary:
	return {"key": "main", "position": target_pos} if key == "" or key == "main" else {}

func gate() -> bool:
	return enabled

func on_hit(_key: String, _amount: float) -> void:
	hits += 1

func on_shot(projectile: Node3D, _enemy: Node3D) -> void:
	spawned.append(projectile)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := StationCoverage.new()
	root.add_child(world)
	factory = FACTORY.new()
	factory.counter_fire = world
	factory.target_provider = target
	factory.battle_enabled = gate
	factory.turret_hit.connect(on_hit)
	factory.projectile_spawned.connect(on_shot)
	world.add_child(factory)
	for kind in ["interceptor", "bomber", "armored"]:
		var enemy: Node3D = factory.spawn_enemy(kind, Vector3(0, 0, 60), world)
		check(is_instance_valid(enemy), kind + " spawned")
		if not is_instance_valid(enemy):
			continue
		enemy.set_physics_process(false)
		var muzzle: Node3D = enemy.find_child(FACTORY.MUZZLES[kind], true, false)
		check(is_instance_valid(muzzle), kind + " muzzle")
		if not is_instance_valid(muzzle):
			continue
		var visual: Node3D = enemy.get_node("Interceptor" if kind == "interceptor" else "Visual")
		visual.look_at(target_pos, Vector3.UP, true)
		var n := spawned.size()
		var before := hits
		enemy.attack_requested.emit(enemy)
		check(spawned.size() == n + 1, kind + " emits physical shot")
		if spawned.size() > n:
			var shot: Node3D = spawned.back()
			check(shot.global_position.distance_to(muzzle.global_position) < 0.001, kind + " muzzle origin")
			check(shot.direction.dot(muzzle.global_basis.z.normalized()) > 0.9999, kind + " +Z direction")
			check(hits == before, kind + " no immediate damage")
			shot._physics_process(1.0)
			check(hits == before + 1, kind + " swept hit")
		visual.rotate_y(deg_to_rad(10))
		n = spawned.size()
		before = hits
		enemy.attack_requested.emit(enemy)
		check(spawned.size() == n + 1, kind + " off-axis fires")
		if spawned.size() > n:
			spawned.back()._physics_process(1.0)
			check(hits == before, kind + " can miss")
		visual.look_at(target_pos, Vector3.UP, true)
		n = spawned.size()
		enemy.attack_requested.emit(enemy)
		check(spawned.size() == n + 1, kind + " in-flight gate setup")
		enabled = false
		before = hits
		if spawned.size() > n:
			spawned.back()._physics_process(1.0)
			check(hits == before and spawned.back().is_queued_for_deletion(), kind + " gate cancels in-flight")
		n = spawned.size()
		enemy.attack_requested.emit(enemy)
		check(spawned.size() == n, kind + " disabled blocks fire")
		enabled = true
		enemy.queue_free()
		await process_frame
	print("RESULT failures=", failures, " shots=", spawned.size(), " hits=", hits)
	world.queue_free()
	quit(1 if failures else 0)