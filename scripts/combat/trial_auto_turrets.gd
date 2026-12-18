extends Node
## 独立白盒自动炮实验；各安装炮台独立计时与锁敌，不是正式 Turret 系统。
const PROJECTILE = preload("res://scripts/combat/trial_projectile.gd")

var trial: Node3D
var cooldowns := {}

func _physics_process(delta: float) -> void:
	if trial == null or not trial.trial_auto_enabled or trial._battle_state != "active":
		return
	if trial._refit != null and trial._refit.visible:
		return
	for key in trial._turret_health:
		if float(trial._turret_health[key]) <= 0.0:
			continue
		var manual_key: String = "main" if trial._view_index == 0 else "%s_%d" % [trial._sector, trial._slot]
		if trial._main_control and manual_key == key:
			# 恢复自动时重新计时，避免退出接管的同一瞬间意外射击。
			cooldowns[key] = trial.trial_auto_interval
			continue
		cooldowns[key] = maxf(0.0, float(cooldowns.get(key, trial.trial_auto_interval)) - delta)
		if float(cooldowns[key]) > 0.0:
			continue
		var target := _select_target(key)
		if target != null and _fire_at(key, target):
			cooldowns[key] = trial.trial_auto_interval

func _joints(key: String) -> Array:
	if key == "main":
		return [trial.main_yaw, trial.main_pitch, trial.main_muzzle]
	var parts := key.split("_")
	var suffix := "_001" if int(parts[1]) == 1 else ""
	var prefix: String = trial.SECTOR_PREFIX[parts[0]]
	var ship: Node = trial.get_node("Ship")
	return [ship.find_child(prefix + "_Yaw" + suffix, true, false), ship.find_child(prefix + "_Pitch" + suffix, true, false), ship.find_child(prefix + "_Muzzle" + suffix, true, false)]

func _aim_angles(key: String, direction: Vector3) -> Dictionary:
	if direction.length_squared() < 0.000001:
		return {}
	var dir := direction.normalized()
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	var center := 0.0
	var yaw_limit: float = trial.main_yaw_limit_degrees
	var up_limit: float = trial.main_elevation_limit_degrees
	var down_limit: float = trial.main_pitch_limit_degrees
	if key != "main":
		var parts := key.split("_")
		var sector: String = parts[0]
		var slot := int(parts[1])
		var reference: Vector3 = trial.VIEWS[trial.SECTOR_VIEWS[sector][slot]][2]
		center = atan2(-reference.x, -reference.z)
		yaw_limit = trial.dorsal_yaw_limit_degrees if sector == "dorsal" else trial.sub_yaw_limit_degrees
		up_limit = trial.sub_elevation_limit_degrees
		down_limit = trial.sub_depression_limit_degrees
	var difference := wrapf(yaw - center, -PI, PI)
	if absf(difference) > deg_to_rad(yaw_limit) + 0.00001 or pitch < -deg_to_rad(down_limit) or pitch > deg_to_rad(up_limit):
		return {}
	return {"yaw": center + difference, "pitch": pitch}

func _intercept(origin: Vector3, target: Node3D) -> Vector3:
	# 线性提前量；目标转弯时是近似预测，弹丸仍可能打空。
	var velocity: Vector3 = target._heading * target.speed if target.is_physics_processing() else Vector3.ZERO
	var relative := target.global_position - origin
	var speed: float = trial.trial_auto_projectile_speed * trial._standard_speed_multiplier()
	var a: float = velocity.length_squared() - speed * speed
	var b := 2.0 * relative.dot(velocity)
	var c := relative.length_squared()
	var time := -1.0
	if absf(a) < 0.0001:
		if b < -0.0001:
			time = -c / b
	else:
		var discriminant: float = b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var t1: float = (-b - sqrt(discriminant)) / (2.0 * a)
			var t2: float = (-b + sqrt(discriminant)) / (2.0 * a)
			if t1 > 0.0:
				time = t1
			if t2 > 0.0 and (time < 0.0 or t2 < time):
				time = t2
	return target.global_position + velocity * maxf(time, 0.0)

func _select_target(key: String) -> Node3D:
	var joints := _joints(key)
	if joints[0] == null or joints[1] == null or joints[2] == null:
		return null
	var muzzle: Node3D = joints[2]
	var nearest: Node3D = null
	var best := INF
	for node in get_tree().get_nodes_in_group("trial_enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or node.hp <= 0.0:
			continue
		var distance: float = muzzle.global_position.distance_to(node.global_position)
		if distance > trial.trial_auto_range or distance >= best:
			continue
		var target := node as Node3D
		var aim := _intercept(muzzle.global_position, target)
		if _aim_angles(key, aim - muzzle.global_position).is_empty():
			continue
		nearest = target
		best = distance
	return nearest

func _fire_at(key: String, target: Node3D) -> bool:
	var joints := _joints(key)
	var yaw_node: Node3D = joints[0]
	var pitch_node: Node3D = joints[1]
	var muzzle: Node3D = joints[2]
	# 炮口随炮塔旋转而移动，重新计算以减少位置变化带来的偏差。
	for iteration in range(2):
		var point := _intercept(muzzle.global_position, target)
		var angles := _aim_angles(key, point - muzzle.global_position)
		if angles.is_empty():
			return false
		yaw_node.rotation.y = angles.yaw
		pitch_node.rotation.x = angles.pitch
	return _launch_standard(key,muzzle)

func _launch_standard(key: String, muzzle: Node3D) -> bool:
	var shot := PROJECTILE.new()
	shot.direction = muzzle.global_basis.y.normalized()
	shot.speed = trial.trial_auto_projectile_speed
	if key == "main":
		shot.scale_speed_at_fixed_range(trial._standard_speed_multiplier())
	shot.damage = trial.trial_auto_damage
	shot.auto_source = key
	trial.get_node("TrialProjectiles").add_child(shot)
	shot.global_position = muzzle.global_position
	return true
