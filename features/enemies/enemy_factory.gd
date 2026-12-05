extends Node3D
## Explicit opt-in factory. Host supplies target provider and battle-state gate.
## target_provider(origin, preferred_key) -> {key: String, position: Vector3} or {}.
## gate() -> bool; false stops new fire and cancels bullets in flight.
## Connect turret_hit to the host's guarded damage method.
signal turret_hit(key: String, amount: float)
signal projectile_spawned(projectile: Node3D, enemy: Node3D)
const INTERCEPTOR_FLIGHT = preload("res://scripts/enemies/trial_interceptor_flight.gd")
const OTHER_FLIGHT = preload("res://features/enemies/other_flight.gd")
const PROJECTILE = preload("res://features/enemies/projectile.gd")
const MODELS = {
	"interceptor": preload("res://features/enemies/assets/interceptor.glb"),
	"bomber": preload("res://features/enemies/assets/bomber.glb"),
	"armored": preload("res://features/enemies/assets/armored.glb"),
}
const MUZZLES = {"interceptor": "Muzzle", "bomber": "Bomber_Muzzle", "armored": "Armored_Muzzle"}
var target_provider: Callable
var battle_enabled: Callable
@export var projectile_speed := 85.0
@export var projectile_damage := 5.0
@export var projectile_hit_radius := 2.0
@export var projectile_lifetime := 4.0

func spawn_enemy(kind: String, location: Vector3, parent: Node3D) -> Node3D:
	if not MODELS.has(kind) or not is_instance_valid(parent) or not target_provider.is_valid():
		return null
	var enemy: Node3D = INTERCEPTOR_FLIGHT.new() if kind == "interceptor" else OTHER_FLIGHT.new()
	var visual: Node3D = MODELS[kind].instantiate()
	visual.name = "Interceptor" if kind == "interceptor" else "Visual"
	enemy.add_child(visual)
	enemy.target_provider = target_provider
	if kind == "armored":
		enemy.flight_mode = "hold"
		enemy.speed = 8.0
		enemy.max_hp = 160.0
		enemy.hit_radius = 7.0
	enemy.set_meta("enemy_kind", kind)
	enemy.attack_requested.connect(_on_attack)
	enemy.position = parent.to_local(location)
	parent.add_child(enemy)
	return enemy

func _on_attack(enemy: Node3D) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not target_provider.is_valid():
		return
	if battle_enabled.is_valid() and not bool(battle_enabled.call()):
		return
	var target: Dictionary = target_provider.call(enemy.global_position, enemy._target_key)
	if target.is_empty():
		return
	var muzzle := enemy.find_child(MUZZLES[enemy.get_meta("enemy_kind")], true, false) as Node3D
	if not is_instance_valid(muzzle):
		push_error("Enemy muzzle missing; attack cancelled")
		return
	var forward := muzzle.global_transform.basis.z.normalized()
	var toward: Vector3 = target.position - muzzle.global_position
	if toward.length_squared() < 0.000001 or toward.length() > enemy.attack_range or forward.dot(toward.normalized()) < cos(deg_to_rad(enemy.fire_cone_degrees)):
		return
	var shot := PROJECTILE.new()
	shot.target_provider = target_provider
	shot.enabled_provider = battle_enabled
	shot.target_key = target.key
	shot.direction = forward
	shot.speed = projectile_speed
	shot.damage = projectile_damage
	shot.hit_radius = projectile_hit_radius
	shot.lifetime = projectile_lifetime
	shot.hit.connect(_on_hit)
	add_child(shot)
	shot.global_position = muzzle.global_position
	projectile_spawned.emit(shot, enemy)

func _on_hit(key: String, amount: float) -> void:
	if battle_enabled.is_valid() and not bool(battle_enabled.call()):
		return
	turret_hit.emit(key, amount)
