extends SceneTree
## 受控炮口朝向：射界内但有偏角应能打偏；对准炮台才造成真实扣血。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for item in scene.get_node("Interceptors").get_children():
		item.set_physics_process(false)
	var enemy: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	enemy.global_position = scene.main_yaw.global_position + Vector3(0, 0, -40)
	var visual: Node3D = enemy.get_node("Interceptor")
	var target: Dictionary = scene._find_trial_target(enemy.global_position)
	var hp_before: float = scene._turret_health[target.key]
	var muzzle: Node3D = visual.find_child("Muzzle", true, false)
	var aim: Vector3 = (target.position - muzzle.global_position).normalized()
	var offset := aim.rotated(Vector3.UP, deg_to_rad(9.0))
	visual.look_at(visual.global_position + offset, Vector3.UP, true)
	var count: int = scene.get_node("TrialProjectiles").get_child_count()
	scene._on_enemy_attack_requested(enemy)
	var created: bool = scene.get_node("TrialProjectiles").get_child_count() == count + 1
	await create_timer(0.8).timeout
	var missed: bool = float(scene._turret_health[target.key]) == hp_before
	# 炮口有偏移，迭代对准炮口而不是模型中心。
	for i in range(3):
		visual.look_at(visual.global_position + (target.position - muzzle.global_position).normalized(), Vector3.UP, true)
	scene._on_enemy_attack_requested(enemy)
	await create_timer(0.8).timeout
	var hit: bool = float(scene._turret_health[target.key]) < hp_before
	var ok := created and missed and hit
	print("OFFSET_WITHIN_CONE_FIRED=", created, " MISSED=", missed, " ALIGNED_DAMAGE=", hit)
	print("ENEMY_MISS_FAILURES=", 0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
