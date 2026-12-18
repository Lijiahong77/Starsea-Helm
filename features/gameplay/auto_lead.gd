extends "res://features/loadout/auto_bridge.gd"
const AIM_GEOMETRY = preload("res://features/gameplay/mount_aim_geometry.gd")
var _aim_rigs := {}

func _solution(key: String, point: Vector3) -> Dictionary:
	var reach := _mount_range(key)
	if reach <= 0.0: return {}
	var yaw: Node3D = trial.main_yaw
	var pitch: Node3D = trial.main_pitch
	var muzzle: Node3D = trial.main_muzzle
	if key != "main":
		var a = bridge.slots[key].adapter
		var index := int(muzzle_indices.get(key,0))
		if index < 0 or index >= a.muzzles.size(): return {}
		yaw = a.yaw_joint; pitch = a.pitch_joint; muzzle = a.muzzles[index]
	var rig = _aim_rigs.get(key)
	if rig == null or not is_instance_valid(rig.muzzle) or rig.muzzle != muzzle:
		rig = AIM_GEOMETRY.new(yaw,pitch,muzzle); _aim_rigs[key] = rig
	return rig.solve(self,key,point,reach)

func _aim_for_shot(key: String, target: Node3D, speed: float) -> bool:
	var direct := _solution(key,target.global_position)
	if direct.is_empty(): return false
	var aim := direct
	if speed > 0.0:
		var predicted := super._intercept(direct.origin,target) if key == "main" and trial._alternate_main.variant() == "standard" else _lead(direct.origin,target,speed)
		if not predicted.is_equal_approx(target.global_position):
			var lead := _solution(key,predicted)
			if not lead.is_empty(): aim = lead
	if key == "main": trial._aim_main_gun(aim.yaw,aim.pitch)
	else:
		var a = bridge.slots[key].adapter
		a.original_yaw.rotation.y = aim.yaw; a.original_pitch.rotation.x = aim.pitch
	return true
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

## A prediction outside the traverse stop must not veto a visible target inside it.
## Aim at the current point in that case; this is a real projectile, not a guaranteed hit.
func _reachable_aim(key: String, origin: Vector3, current: Vector3, predicted: Vector3) -> Vector3:
	if _aim_angles(key, current - origin).is_empty() or _aim_angles(key, predicted - origin).is_empty(): return current
	return predicted

func _intercept(origin: Vector3, target: Node3D) -> Vector3:
	return _reachable_aim("main", origin, target.global_position, super._intercept(origin, target))

func _mount_range(key: String) -> float:
	if key == "main":
		var weapon = trial._alternate_main
		return trial.trial_auto_range if weapon.variant() == "standard" else float(weapon.config[weapon.variant()].range)
	if not bridge.slots.has(key): return 0.0
	var cfg: Dictionary = bridge.variants.get(bridge.slots[key].variant, {})
	return float(cfg.get("range", 0.0))

## Geometric opportunity, not readiness: do not rotate mounts, select a target,
## advance timers, or exclude the gun that is currently under manual control.
func can_counter_from(_enemy: Node3D, point: Vector3) -> bool:
	for key: String in trial._turret_health:
		if trial._turret_health[key] <= 0.0: continue
		if not _solution(key,point).is_empty(): return true
	return false

## Interior world positions (not edge-of-arc targets), measured from each surviving
## mount. The flight controller still checks coverage and routes around the hull.
func counter_waypoints(enemy: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for key: String in trial._turret_health:
		var reach := _mount_range(key)
		if trial._turret_health[key] <= 0.0 or reach <= 0.0: continue
		var center := Vector3.FORWARD
		var limit: float = trial.main_yaw_limit_degrees
		if key != "main":
			var parts := key.split("_")
			center = trial.VIEWS[trial.SECTOR_VIEWS[parts[0]][int(parts[1])]][2]
			center.y = 0.0
			center = center.normalized()
			limit = trial.dorsal_yaw_limit_degrees if parts[0] == "dorsal" else trial.sub_yaw_limit_degrees
		var distance := minf(65.0, minf(reach, float(enemy.attack_range)) * 0.72)
		for fraction: float in [0.0, -0.50, 0.50]:
			var dir := (center.rotated(Vector3.UP, deg_to_rad(limit * fraction)) + Vector3.UP * 0.16).normalized()
			points.append(trial._turret_position(key) + dir * distance)
	return points

func _select_target(key: String) -> Node3D:
	if key == "main" and trial._alternate_main.variant() != "standard":
		return _alternate_target()
	# Preserve nearest-target ordering from the current lip. Eligibility alone
	# is evaluated at the pose that would actually fire.
	var origin: Vector3 = trial.main_muzzle.global_position
	if key != "main":
		if not bridge.slots.has(key): return null
		var a = bridge.slots[key].adapter
		var index := int(muzzle_indices.get(key,0))
		if index < 0 or index >= a.muzzles.size(): return null
		a.sync_joints(); origin = a.muzzles[index].global_position
	var best := INF
	var nearest: Node3D
	for target in get_tree().get_nodes_in_group("trial_enemies"):
		if not is_instance_valid(target) or target.is_queued_for_deletion() or target.hp <= 0.0: continue
		var distance: float = origin.distance_squared_to(target.global_position)
		if distance >= best or _solution(key,target.global_position).is_empty(): continue
		best = distance
		nearest = target
	return nearest

func _fire_at(key: String, target: Node3D) -> bool:
	if key == "main":
		var weapon = trial._alternate_main
		if weapon.variant() == "standard":
			if not _aim_for_shot(key,target,trial.trial_auto_projectile_speed * trial._standard_speed_multiplier()): return false
			return _launch_standard(key,trial.main_muzzle)
		if not weapon.operational() or weapon.manual_seat() or not aim_alternate_main(target): return false
		return weapon.launch_star(key) != null if weapon.variant() == "starburst" else weapon.begin_beam(target) != null
	if not is_instance_valid(target) or target.is_queued_for_deletion() or target.hp <= 0.0: return false
	var cfg: Dictionary = bridge.config(key)
	if cfg.is_empty() or trial._battle_state != "active" or trial._refit.visible or float(trial._turret_health.get(key, 0.0)) <= 0.0: return false
	var index := int(muzzle_indices.get(key, 0))
	if not _aim_for_shot(key,target,cfg.projectile_speed): return false
	var result: Dictionary = bridge.prepare_fire(key, index, float(trial._turret_health.get(key, 0.0)), true)
	if result.is_empty(): return false
	return trial._spawn_variant_shots(result, cfg, key, target) != null

func _alternate_target() -> Node3D:
	var weapon = trial._alternate_main
	if weapon.has_beam(): return null
	var id: String = weapon.variant()
	var cfg: Dictionary = weapon.config[id]
	var origin: Vector3 = trial.main_muzzle.global_position
	var best_group := -1
	var nearest := INF
	var selected: Node3D
	var candidates: Array[Node3D] = []
	for enemy in get_tree().get_nodes_in_group("trial_enemies"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.hp > 0.0 and not _solution("main",enemy.global_position).is_empty(): candidates.append(enemy)
	for enemy in candidates:
		var group_size := 1
		if id == "starburst":

			for other in candidates:
				if other != enemy and enemy.global_position.distance_to(other.global_position) <= float(cfg.blast_radius): group_size += 1
		var distance := origin.distance_squared_to(enemy.global_position)
		if group_size > best_group or (group_size == best_group and distance < nearest):
			best_group = group_size
			nearest = distance
			selected = enemy
	return selected

func aim_alternate_main(target: Node3D) -> bool:
	var weapon = trial._alternate_main
	var id: String = weapon.variant()
	if id == "standard": return false
	var cfg: Dictionary = weapon.config[id]
	return is_instance_valid(target) and not target.is_queued_for_deletion() and target.hp > 0.0 and _aim_for_shot("main",target,cfg.projectile_speed if id == "starburst" else 0.0)
