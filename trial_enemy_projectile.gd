extends Node3D
## 白盒敌方测试弹：沿发射时炮口方向直飞，允许射偏，不追踪目标。
signal arrived(turret_id: String, amount: float)
var target_position := Vector3.ZERO
var direction := Vector3.FORWARD
var turret_id := ""
var damage := 5.0
var speed := 85.0
var hit_radius := 2.0
var lifetime := 3.0

func _ready() -> void:
	var visual := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.25
	ball.height = 0.5
	visual.mesh = ball
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.15, 0.1)
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	var start := global_position
	var segment := direction.normalized() * speed * delta
	var length_sq := segment.length_squared()
	var t := 0.0 if length_sq < 0.000001 else clampf((target_position - start).dot(segment) / length_sq, 0.0, 1.0)
	if target_position.distance_squared_to(start + segment * t) <= hit_radius * hit_radius:
		global_position = start + segment * t
		arrived.emit(turret_id, damage)
		queue_free()
	else:
		global_position = start + segment
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
