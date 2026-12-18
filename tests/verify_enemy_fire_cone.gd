extends SceneTree
## 固定敌机并直接请求射击：验证射界外拒绝、射界内从炮口沿机头射击。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	var enemy: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	enemy.global_position = scene.main_yaw.global_position + Vector3(0, 0, -30)
	var visual: Node3D = enemy.get_node("Interceptor")
	visual.look_at(visual.global_position + Vector3.FORWARD, Vector3.UP, true)
	var shots := scene.get_node("TrialProjectiles")
	var before := shots.get_child_count()
	scene._on_enemy_attack_requested(enemy)
	var blocked := shots.get_child_count() == before
	print("OUTSIDE_CONE_BLOCKED=", blocked)
	if not blocked:
		print("ENEMY_CONE_FAILURES=1")
		scene.queue_free()
		quit(1)
		return
	var target: Vector3 = scene._turret_position("main")
	visual.look_at(target, Vector3.UP, true)
	scene._on_enemy_attack_requested(enemy)
	var spawned := shots.get_child_count() == before + 1
	var aligned := false
	var muzzle_ok := false
	if spawned:
		var shot: Node3D = shots.get_child(shots.get_child_count() - 1)
		var direction = shot.get("direction")
		var muzzle: Node3D = visual.find_child("Muzzle", true, false)
		aligned = direction is Vector3 and (direction as Vector3).normalized().dot(muzzle.global_basis.z.normalized()) > 0.999
		muzzle_ok = shot.global_position.distance_to(muzzle.global_position) < 0.001
	var ok := spawned and aligned and muzzle_ok
	print("INSIDE_CONE_SHOT=", spawned, " MUZZLE=", muzzle_ok, " FORWARD=", aligned)
	print("ENEMY_CONE_FAILURES=", 0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
