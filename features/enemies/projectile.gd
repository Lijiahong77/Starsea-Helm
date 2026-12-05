extends Node3D
## Non-homing visible trial projectile. Target location is sampled every physics tick.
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
	var visual := MeshInstance3D.new()
	var mesh_ball := SphereMesh.new()
	mesh_ball.radius = 0.3
	mesh_ball.height = 0.6
	visual.mesh = mesh_ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.18, 0.05)
	visual.material_override = mat
	add_child(visual)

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
			hit.emit(target_key, damage)
			queue_free()
			return
	global_position += segment
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
