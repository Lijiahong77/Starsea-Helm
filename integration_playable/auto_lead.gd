extends "res://integration_loadout/auto_bridge.gd"
## Keep the original linear intercept, using the mapped variant's shot speed.
func _lead(origin: Vector3, target: Node3D, projectile_speed: float) -> Vector3:
	var velocity: Vector3 = target._heading * target.speed * target.interference.movement if target.is_physics_processing() else Vector3.ZERO
	var relative: Vector3 = target.global_position - origin
	var a := velocity.length_squared() - projectile_speed * projectile_speed
	var b := 2.0 * relative.dot(velocity)
	var c := relative.length_squared()
	var time := -1.0
	if absf(a) < 0.0001:
		if b < -0.0001:
			time = -c / b
	else:
		var discriminant := b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var t1 := (-b - sqrt(discriminant)) / (2.0 * a)
			var t2 := (-b + sqrt(discriminant)) / (2.0 * a)
			if t1 > 0.0: time = t1
			if t2 > 0.0 and (time < 0.0 or t2 < time): time = t2
	return target.global_position + velocity * maxf(time, 0.0)

func _select_target(key: String) -> Node3D:
	if key == "main": return super._select_target(key)
	var cfg: Dictionary = bridge.config(key)
	if cfg.is_empty(): return null
	var adapter = bridge.slots[key].adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(int(muzzle_indices.get(key, 0)))
	if pose.is_empty(): return null
	var best := INF
	var nearest: Node3D
	for target in get_tree().get_nodes_in_group("trial_enemies"):
		if not is_instance_valid(target) or target.is_queued_for_deletion() or target.hp <= 0.0: continue
		var distance: float = pose.position.distance_to(target.global_position)
		if distance > float(cfg.range) or distance >= best: continue
		var aim := _lead(pose.position, target, float(cfg.projectile_speed))
		if _aim_angles(key, aim - pose.position).is_empty(): continue
		best = distance
		nearest = target
	return nearest

func _fire_at(key: String, target: Node3D) -> bool:
	if key == "main": return super._fire_at(key, target)
	if not is_instance_valid(target) or target.is_queued_for_deletion() or target.hp <= 0.0: return false
	var cfg: Dictionary = bridge.config(key)
	if cfg.is_empty() or trial._battle_state != "active" or trial._refit.visible or float(trial._turret_health.get(key, 0.0)) <= 0.0: return false
	var adapter = bridge.slots[key].adapter
	var index := int(muzzle_indices.get(key, 0))
	for iteration in range(2):
		adapter.sync_joints()
		var pose: Dictionary = adapter.muzzle_pose(index)
		if pose.is_empty() or pose.position.distance_to(target.global_position) > float(cfg.range): return false
		var angles := _aim_angles(key, _lead(pose.position, target, float(cfg.projectile_speed)) - pose.position)
		if angles.is_empty(): return false
		adapter.original_yaw.rotation.y = angles.yaw
		adapter.original_pitch.rotation.x = angles.pitch
	var result: Dictionary = bridge.prepare_fire(key, index, float(trial._turret_health.get(key, 0.0)), true)
	if result.is_empty(): return false
	return trial._spawn_variant_shots(result, cfg, key, target) != null
