extends "res://scripts/combat/trial_auto_turrets.gd"
## Replace TrialAutoTurrets with this subclass; set trial and bridge before add_child.
## The owner must disable the original auto node, never run both.
var bridge: Node
var muzzle_indices := {} # caller chooses; no implicit salvo/alternation

## Missing timers start at the installed weapon's full interval on the first physics tick.
func cooldown_remaining(key: String, interval: float) -> float:
	return float(cooldowns.get(key, interval))

func _physics_process(delta: float) -> void:
	if trial == null or bridge == null or not trial.trial_auto_enabled or trial._battle_state != "active" or (trial._refit != null and trial._refit.visible):
		return
	for key in trial._turret_health:
		var timer_scale := 1.0
		if trial.has_method("is_turret_jammed") and trial.is_turret_jammed(key):
			timer_scale = clampf(float(trial.progression.support_trial.get("jammed_auto_timer_multiplier", 0.5)), 0.0, 1.0)
		if float(trial._turret_health[key]) <= 0.0:
			continue
		var info: Dictionary = {} if key == "main" else bridge.config(key)
		if key != "main" and info.is_empty():
			continue
		var interval: float = trial._standard_auto_interval() if key == "main" else float(info.auto_fire_interval)
		var manual_key: String = "main" if trial._view_index == 0 else "%s_%d" % [trial._sector, trial._slot]
		if trial._main_control and manual_key == key:
			cooldowns[key] = interval
			continue
		cooldowns[key] = maxf(0.0, float(cooldowns.get(key, interval)) - delta * timer_scale)
		if key == "main" and is_zero_approx(cooldowns[key]):
			cooldowns[key] = 0.0
		if float(cooldowns[key]) > 0.0:
			continue
		var target := _select_target(key)
		if target != null and _fire_at(key, target):
			cooldowns[key] = interval

func _select_target(key: String) -> Node3D:
	if key == "main":
		return super._select_target(key)
	var cfg: Dictionary = bridge.config(key)
	if cfg.is_empty():
		return null
	var a = bridge.slots[key].adapter
	a.sync_joints()
	var pose: Dictionary = a.muzzle_pose(int(muzzle_indices.get(key, 0)))
	if pose.is_empty():
		return null
	var nearest: Node3D = null
	var best := INF
	for node in get_tree().get_nodes_in_group("trial_enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or node.hp <= 0.0:
			continue
		var dist: float = pose.position.distance_to(node.global_position)
		if dist > float(cfg.range) or dist >= best:
			continue
		if _aim_angles(key, node.global_position - pose.position).is_empty():
			continue
		best = dist
		nearest = node
	return nearest

func _fire_at(key: String, target: Node3D) -> bool:
	if key == "main":
		return super._fire_at(key, target)
	if not is_instance_valid(target) or target.is_queued_for_deletion() or target.hp <= 0.0:
		return false
	var cfg: Dictionary = bridge.config(key)
	if cfg.is_empty() or trial._battle_state != "active" or (trial._refit != null and trial._refit.visible) or float(trial._turret_health.get(key, 0.0)) <= 0.0:
		return false
	var a = bridge.slots[key].adapter
	var index := int(muzzle_indices.get(key, 0))
	# Position moves with the joints. Explicitly synchronize during each aim pass.
	for iteration in range(2):
		a.sync_joints()
		var pose: Dictionary = a.muzzle_pose(index)
		if pose.is_empty() or pose.position.distance_to(target.global_position) > float(cfg.range):
			return false
		var angles := _aim_angles(key, target.global_position - pose.position)
		if angles.is_empty():
			return false
		a.original_yaw.rotation.y = angles.yaw
		a.original_pitch.rotation.x = angles.pitch
	var result: Dictionary = bridge.prepare_fire(key, index, float(trial._turret_health.get(key, 0.0)), true)
	if result.is_empty():
		return false
	var shot = PROJECTILE.new()
	shot.direction = result.direction
	shot.speed = float(cfg.projectile_speed)
	shot.damage = float(cfg.projectile_damage)
	shot.lifetime = float(cfg.projectile_max_lifetime)
	shot.auto_source = key
	trial.get_node("TrialProjectiles").add_child(shot)
	shot.global_position = result.position
	return true
