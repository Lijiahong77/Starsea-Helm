extends Node3D
## Non-homing visible trial projectile. Target location is sampled every physics tick.
const READOUT = preload("res://scripts/combat/round_readout.gd")
var is_jammer := false
signal hit(key: String, amount: float)
var target_provider: Callable
var enabled_provider: Callable
var target_key := ""
var direction := Vector3.FORWARD
var speed := 85.0
var damage := 5.0
var hit_radius := 2.0
var lifetime := 4.0

func _ready() -> void:
	READOUT.incoming(self, direction, is_jammer)

func _physics_process(delta: float) -> void:
	if enabled_provider.is_valid() and not bool(enabled_provider.call()):
		queue_free()
		return
	var start := global_position
	var segment := direction.normalized() * speed * minf(delta, lifetime)
	var target: Dictionary = target_provider.call(start, target_key) if target_provider.is_valid() else {}
	# Only the originally targeted living turret may be hit; no retarget mid-flight.
	if not target.is_empty() and target.get("key", "") == target_key:
		var position: Vector3 = target.position
		var length_sq := segment.length_squared()
		var t := 0.0 if length_sq < 0.000001 else clampf((position - start).dot(segment) / length_sq, 0.0, 1.0)
		if position.distance_squared_to(start + segment * t) <= hit_radius * hit_radius:
			global_position = start + segment * t
			if not is_jammer: READOUT.contact(get_parent().get_parent(), global_position, true)
			hit.emit(target_key, damage)
			queue_free()
			return
	global_position += segment
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
