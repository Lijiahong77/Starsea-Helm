extends "res://features/enemies/enemy_factory.gd"
const COUNTER_RETURN = preload("res://features/gameplay/counter_return.gd")
var counter_fire: Node
var jammer_target_provider: Callable
@export_range(0.1, 3.0, 0.1) var blind_grace_seconds := 1.0
@export_range(0.5, 4.0, 0.1) var counter_window_seconds := 1.5
@export_range(4.0, 40.0, 0.5) var blind_return_speed := 22.0
## Current ship mesh bounds fit within 30 m of the flight center; add each aircraft radius.
@export_range(30.0, 40.0, 0.5) var hull_clearance_radius := 32.0
const COMPAT_FLIGHT = preload("res://features/gameplay/other_flight.gd")
const ARMORED_FLIGHT = preload("res://features/gameplay/armored_flight.gd")
const SUPPORT_FLIGHT = preload("res://features/gameplay/support_flight.gd")
const ART_V01 = preload("res://features/enemies/enemy_art_v01.gd")
const SUPPORT_KINDS := ["jammer", "drone_carrier"]
signal drone_spawned(enemy: Node3D)
signal jammer_hit(key: String)
var support_trial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://features/gameplay/support_trial.json"))
var armored_trial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://features/gameplay/armored_trial.json"))

## Extension builders return a flight using the same counter-return and emission contract.
var extra_builders := {}

func register_enemy_kind(kind: String, builder: Callable) -> bool:
	if kind.is_empty() or has_enemy_kind(kind) or not builder.is_valid(): return false
	extra_builders[kind] = builder
	return true

func has_enemy_kind(kind: String) -> bool:
	return kind in ["interceptor", "bomber", "armored"] or kind in SUPPORT_KINDS or extra_builders.has(kind)

func spawn_enemy(kind: String, location: Vector3, parent: Node3D) -> Node3D:
	if not is_instance_valid(counter_fire) or not counter_fire.has_method("can_counter_from") or not counter_fire.has_method("counter_waypoints"):
		push_error("Playable factory requires live counter-fire geometry")
		return null
	var enemy := _build_enemy(kind, location, parent)
	if not is_instance_valid(enemy): return null
	if not "counter_return" in enemy or not enemy.has_method("finish_counter_return"):
		push_error("Playable flight lacks counter-return contract: " + kind)
		enemy.queue_free()
		return null
	if enemy.counter_return == null:
		enemy.counter_return = COUNTER_RETURN.new(counter_fire, blind_grace_seconds, counter_window_seconds, blind_return_speed, hull_clearance_radius)
	return enemy

func _build_enemy(kind: String, location: Vector3, parent: Node3D) -> Node3D:
	if extra_builders.has(kind):
		return extra_builders[kind].call(self, location, parent)
	if kind in SUPPORT_KINDS:
		if not is_instance_valid(parent) or not target_provider.is_valid(): return null
		var support = SUPPORT_FLIGHT.new()
		var model: Node3D = ART_V01.build(kind)
		model.name = "Visual"
		support.add_child(model)
		support.target_provider = jammer_target_provider.bind(support) if kind == "jammer" and jammer_target_provider.is_valid() else target_provider
		support.support_kind = kind
		support.speed = float(support_trial.jammer_speed if kind == "jammer" else support_trial.carrier_speed)
		support.attack_interval = float(support_trial.jammer_interval if kind == "jammer" else support_trial.carrier_launch_interval)
		support.orbit_radius = float(support_trial.orbit_radius)
		support.sway_frequency = float(support_trial.jammer_sway_frequency)
		support.launch_limit = int(support_trial.carrier_drone_limit)
		if kind == "drone_carrier":
			support.bay_seconds = float(support_trial.carrier_bay_open_seconds)
			support.bay_allowed = _carrier_may_open.bind(support)
		support.set_meta("enemy_kind", kind)
		support.attack_requested.connect(_on_support_attack)
		support.position = parent.to_local(location)
		parent.add_child(support)
		return support
	if kind in ["interceptor", "drone"]:
		if not is_instance_valid(parent) or not target_provider.is_valid(): return null
		var interceptor = INTERCEPTOR_FLIGHT.new()
		var body := ART_V01.build(kind)
		body.name = "Interceptor"
		interceptor.add_child(body)
		interceptor.target_provider = target_provider
		interceptor.set_meta("enemy_kind", "interceptor") # Shared flight, damage and emitter contract.
		if kind == "drone": interceptor.set_meta("drone_surrogate", true) # Existing contact/registration tag.
		interceptor.attack_requested.connect(_on_attack)
		interceptor.position = parent.to_local(location)
		parent.add_child(interceptor)
		return interceptor
	if kind not in ["bomber", "armored"] or not is_instance_valid(parent) or not target_provider.is_valid():
		return null
	var enemy = ARMORED_FLIGHT.new() if kind == "armored" else COMPAT_FLIGHT.new()
	var visual: Node3D = ART_V01.build(kind)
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

func _on_attack(enemy: Node3D) -> void:
	if is_instance_valid(enemy) and enemy.hp > 0.0 and enemy.counter_return != null and enemy.counter_return.may_attack(enemy):
		super._on_attack(enemy)

func _carrier_may_open(enemy: Node3D) -> bool:
	return enemy.is_inside_tree() and not enemy.is_queued_for_deletion() and enemy.hp > 0.0 and enemy.launched < enemy.launch_limit and (not battle_enabled.is_valid() or battle_enabled.call()) and enemy.counter_return != null and enemy.counter_return.may_attack(enemy)

func _on_support_attack(enemy: Node3D) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0 or (battle_enabled.is_valid() and not battle_enabled.call()): return
	if enemy.counter_return == null or not enemy.counter_return.may_attack(enemy): return
	if enemy.support_kind == "drone_carrier":
		if enemy.launched >= enemy.launch_limit or not enemy.bay_ready(): return
		var marker_name := "Drone_Release_L" if enemy.launched % 2 == 0 else "Drone_Release_R"
		var marker := enemy.find_child(marker_name, true, false) as Node3D
		if marker == null: push_error("Drone release marker missing"); return
		var drone := spawn_enemy("drone", marker.global_position, enemy.get_parent())
		if drone == null: return
		drone.visual.global_basis = marker.global_basis.orthonormalized()
		drone._heading = drone.visual.global_basis.z.normalized()
		ART_V01.show_drone_release(drone.visual)
		enemy.launched += 1
		drone_spawned.emit(drone)
		return
	var target: Dictionary = enemy.target_provider.call(enemy.global_position, enemy._target_key)
	var muzzle := enemy.find_child("Jammer_Muzzle", true, false) as Node3D
	if target.is_empty() or target.key != enemy._target_key or muzzle == null: return
	var forward := muzzle.global_basis.z.normalized()
	var toward: Vector3 = target.position - muzzle.global_position
	if toward.length_squared() < 0.001 or toward.length() > enemy.attack_range or forward.dot(toward.normalized()) < cos(deg_to_rad(35.0)): return
	var shot := PROJECTILE.new()
	shot.target_provider = target_provider
	shot.enabled_provider = battle_enabled
	shot.target_key = target.key
	shot.direction = forward
	shot.speed = float(support_trial.jammer_projectile_speed)
	shot.hit_radius = float(support_trial.jammer_projectile_radius)
	shot.is_jammer = true
	shot.damage = 0.0
	shot.hit.connect(_on_jammer_hit)
	add_child(shot)
	shot.global_position = muzzle.global_position
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.1, 1.0)
	shot.get_child(0).material_override = material
	shot.get_child(0).scale = Vector3.ONE * 2.5
	enemy.jam_shot_order.erase(shot.target_key)
	enemy.jam_shot_order.append(shot.target_key)
	enemy.choose_after_shot = true
	projectile_spawned.emit(shot, enemy)

func _on_jammer_hit(key: String, _amount: float) -> void:
	if not battle_enabled.is_valid() or battle_enabled.call(): jammer_hit.emit(key)
