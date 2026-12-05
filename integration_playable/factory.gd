extends "res://integration_enemy/enemy_factory.gd"
const COMPAT_FLIGHT = preload("res://integration_playable/other_flight.gd")
const ARMORED_FLIGHT = preload("res://integration_playable/armored_flight.gd")
const SUPPORT_FLIGHT = preload("res://integration_playable/support_flight.gd")
const SUPPORT_MODELS = {"jammer": preload("res://integration_playable/assets/jammer.glb"), "drone_carrier": preload("res://integration_playable/assets/drone_carrier.glb")}
signal drone_spawned(enemy: Node3D)
signal jammer_hit(key: String)
var support_trial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://integration_playable/support_trial.json"))
var armored_trial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://integration_playable/armored_trial.json"))

## Extension builders receive (factory, world_position, parent), return a fully wired enemy.
var extra_builders := {}

func register_enemy_kind(kind: String, builder: Callable) -> bool:
	if kind.is_empty() or has_enemy_kind(kind) or not builder.is_valid(): return false
	extra_builders[kind] = builder
	return true

func has_enemy_kind(kind: String) -> bool:
	return kind in ["interceptor", "bomber", "armored"] or SUPPORT_MODELS.has(kind) or extra_builders.has(kind)

func spawn_enemy(kind: String, location: Vector3, parent: Node3D) -> Node3D:
	if extra_builders.has(kind):
		return extra_builders[kind].call(self, location, parent)
	if SUPPORT_MODELS.has(kind):
		if not is_instance_valid(parent) or not target_provider.is_valid(): return null
		var support = SUPPORT_FLIGHT.new()
		var model: Node3D = SUPPORT_MODELS[kind].instantiate()
		model.name = "Visual"
		support.add_child(model)
		support.target_provider = target_provider
		support.support_kind = kind
		support.speed = float(support_trial.jammer_speed if kind == "jammer" else support_trial.carrier_speed)
		support.attack_interval = float(support_trial.jammer_interval if kind == "jammer" else support_trial.carrier_launch_interval)
		support.orbit_radius = float(support_trial.orbit_radius)
		support.sway_frequency = float(support_trial.jammer_sway_frequency)
		support.launch_limit = int(support_trial.carrier_drone_limit)
		support.set_meta("enemy_kind", kind)
		support.attack_requested.connect(_on_support_attack)
		support.position = parent.to_local(location)
		parent.add_child(support)
		return support
	if kind == "interceptor":
		return super.spawn_enemy(kind, location, parent)
	if kind not in ["bomber", "armored"] or not is_instance_valid(parent) or not target_provider.is_valid():
		return null
	var enemy = ARMORED_FLIGHT.new() if kind == "armored" else COMPAT_FLIGHT.new()
	var visual: Node3D = MODELS[kind].instantiate()
	visual.name = "Visual"
	enemy.add_child(visual)
	enemy.target_provider = target_provider
	if kind == "armored":
		enemy.flight_mode = "hold"
		enemy.speed = float(armored_trial.enemy_speed)
		enemy.attack_range = float(armored_trial.enemy_attack_range)
		enemy.attack_interval = float(armored_trial.enemy_attack_interval)
		enemy.fire_cone_degrees = float(armored_trial.enemy_fire_cone_degrees)
		enemy.hold_distance_fraction = float(armored_trial.enemy_hold_distance_fraction)
		enemy.max_hp = float(armored_trial.enemy_hp)
		enemy.hit_radius = float(armored_trial.enemy_hit_radius)
		enemy.trial_armor_multiplier = float(armored_trial.enemy_damage_multiplier)
		enemy.shield_max = float(armored_trial.get("enemy_shield_hp", 60.0))
	enemy.set_meta("enemy_kind", kind)
	enemy.attack_requested.connect(_on_attack)
	enemy.position = parent.to_local(location)
	parent.add_child(enemy)
	return enemy

func _on_support_attack(enemy: Node3D) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0 or (battle_enabled.is_valid() and not battle_enabled.call()): return
	if enemy.support_kind == "drone_carrier":
		if enemy.launched >= enemy.launch_limit: return
		var marker_name := "Drone_Release_L" if enemy.launched % 2 == 0 else "Drone_Release_R"
		var marker := enemy.find_child(marker_name, true, false) as Node3D
		if marker == null: push_error("Drone release marker missing"); return
		var drone := spawn_enemy("interceptor", marker.global_position, enemy.get_parent())
		if drone == null: return
		drone.set_meta("enemy_kind", "interceptor") # Existing attack path; explicit test surrogate.
		drone.set_meta("drone_surrogate", true)
		drone.scale = Vector3.ONE * float(support_trial.drone_scale)
		enemy.launched += 1
		drone_spawned.emit(drone)
		return
	var target: Dictionary = target_provider.call(enemy.global_position, enemy._target_key)
	var muzzle := enemy.find_child("Jammer_Muzzle", true, false) as Node3D
	if target.is_empty() or muzzle == null: return
	var forward := muzzle.global_basis.z.normalized()
	var toward: Vector3 = target.position - muzzle.global_position
	if toward.length_squared() < 0.001 or forward.dot(toward.normalized()) < cos(deg_to_rad(35.0)): return
	var shot := PROJECTILE.new()
	shot.target_provider = target_provider
	shot.enabled_provider = battle_enabled
	shot.target_key = target.key
	shot.direction = forward
	shot.speed = float(support_trial.jammer_projectile_speed)
	shot.hit_radius = float(support_trial.jammer_projectile_radius)
	shot.damage = 0.0
	shot.hit.connect(_on_jammer_hit)
	add_child(shot)
	shot.global_position = muzzle.global_position
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.1, 1.0)
	shot.get_child(0).material_override = material
	shot.get_child(0).scale = Vector3.ONE * 2.5
	projectile_spawned.emit(shot, enemy)

func _on_jammer_hit(key: String, _amount: float) -> void:
	if not battle_enabled.is_valid() or battle_enabled.call(): jammer_hit.emit(key)
