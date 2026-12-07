extends Node3D
## 独立白盒弹丸：对测试敌机做线段-球命中，不连接正式战斗。
@export var speed := 80.0
@export var lifetime := 3.0
@export var damage := 10.0
@export var hit_radius := 0.16
@export var explosion_radius := 0.0
var direction := Vector3.FORWARD
## 空字符串是玩家手动射击；非空为自动炮位 ID，用于区分反馈。
var auto_source := ""
## Negative = ordinary damage; special armor effectiveness is opt-in trial data.
var armor_multiplier := -1.0
var interference_duration := 0.0
var interference_movement_multiplier := 1.0
var interference_attack_multiplier := 1.0
var _age := 0.0
var _clip_final_step := false
var eligible_target := Callable() # Optional alternate main mount range/arc constraint.
var homing_target: Node3D
var homing_turn_degrees_per_second := 0.0

func _ready() -> void:
	var visual := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	visual.mesh = ball
	if homing_turn_degrees_per_second > 0.0:
		visual.scale = Vector3(1.0, 1.0, 3.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.65, 0.15)
	visual.material_override = material
	add_child(visual)
	if homing_turn_degrees_per_second > 0.0:
		_orient_missile()

func _orient_missile() -> void:
	var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	look_at(global_position + direction, up)

## Standard gun only: trade flight time for speed, never add range on the last physics tick.
func scale_speed_at_fixed_range(multiplier: float) -> void:
	speed *= multiplier
	lifetime /= multiplier
	_clip_final_step = true

func _physics_process(delta: float) -> void:
	if _clip_final_step:
		delta = minf(delta, lifetime - _age)
	if is_instance_valid(homing_target) and not homing_target.is_queued_for_deletion() and homing_target.hp > 0.0:
		var desired := (homing_target.global_position - global_position).normalized()
		if desired.length_squared() > 0.0:
			var angle := direction.angle_to(desired)
			var step := deg_to_rad(maxf(0.0, homing_turn_degrees_per_second)) * delta
			if angle > 0.00001:
				var axis := direction.cross(desired)
				if axis.length_squared() < 0.000001:
					axis = direction.cross(Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT)
				direction = direction.rotated(axis.normalized(), minf(angle, step)).normalized()
	if homing_turn_degrees_per_second > 0.0:
		_orient_missile()
	var start := global_position
	var finish := start + direction * speed * delta
	# 线段检测避免高速弹丸一帧跨过目标；只检测试玩敌机，不检测船体。
	var hit := first_contact(start, finish, get_tree().get_nodes_in_group("trial_enemies"), hit_radius, eligible_target)
	var closest: Node3D = hit.get("enemy")
	if closest != null:
		global_position = hit.point
		if explosion_radius > 0.0:
			_explode(closest)
		else:
			_apply_damage(closest)
		queue_free()
		return
	global_position = finish
	_age += delta
	if _age >= lifetime:
		queue_free()

## Both physical shots and beam pulses stop at the first shield/body surface.
static func first_contact(start: Vector3, finish: Vector3, enemies: Array, projectile_radius: float, eligible := Callable()) -> Dictionary:
	var closest: Node3D = null
	var closest_t := INF
	var segment := finish - start
	var segment_length_sq := segment.length_squared()
	for node in enemies:
		if not is_instance_valid(node) or node.is_queued_for_deletion() or node.hp <= 0.0:
			continue
		if eligible.is_valid() and not eligible.call(node):
			continue
		var enemy := node as Node3D
		var t := -1.0
		if enemy.has_method("shield_segment_hit") and enemy.shield_hp > 0.0:
			# Use the visible surface itself, not the larger inner body sphere.
			# The projectile center is a point here so the impact is on that surface.
			t = enemy.shield_segment_hit(start, finish)
		else:
			# Original spherical hit volume, expanded by the projectile hit radius.
			# Compare entry times, not center projections, across different enemies.
			var radius: float = node.hit_radius + projectile_radius
			var offset := start - enemy.global_position
			var c := offset.length_squared() - radius * radius
			if c <= 0.0:
				t = 0.0
			elif segment_length_sq > 0.000000000001:
				var b := offset.dot(segment)
				var discriminant := b * b - segment_length_sq * c
				if discriminant >= 0.0:
					var entry := (-b - sqrt(discriminant)) / segment_length_sq
					if entry >= 0.0 and entry <= 1.0:
						t = entry
		if t >= 0.0 and t < closest_t:
			closest = enemy
			closest_t = t
	return {} if closest == null else {"enemy": closest, "point": start + segment * closest_t}

func _apply_damage(enemy: Node3D) -> void:
	if interference_duration > 0.0 and enemy.has_method("apply_interference"):
		enemy.apply_interference(interference_duration, interference_movement_multiplier, interference_attack_multiplier)
	if armor_multiplier >= 0.0 and enemy.has_method("take_armored_damage"):
		enemy.take_armored_damage(damage, auto_source, armor_multiplier)
	else:
		enemy.take_trial_damage(damage, auto_source)

func _explode(direct: Node3D) -> void:
	var point := global_position
	_show_explosion(point)
	# Snapshot the live candidates before callbacks can clear the wave. The direct
	# target is always included once, even if its center lies outside the radius.
	var targets: Array[Node3D] = []
	if direct != null: targets.append(direct)
	for node in get_tree().get_nodes_in_group("trial_enemies"):
		if node != direct and is_instance_valid(node) and not node.is_queued_for_deletion() and node.hp > 0.0 and node.global_position.distance_squared_to(point) <= explosion_radius * explosion_radius:
			if not eligible_target.is_valid() or eligible_target.call(node):
				targets.append(node)
	for enemy in targets:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.hp > 0.0:
			_apply_damage(enemy)

func _show_explosion(point: Vector3) -> void:
	var flash := MeshInstance3D.new()
	flash.name = "AreaExplosion"
	var sphere := SphereMesh.new()
	sphere.radius = explosion_radius
	sphere.height = explosion_radius * 2.0
	flash.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.48, 0.08, 0.25)
	flash.material_override = material
	get_parent().get_parent().add_child(flash)
	flash.global_position = point
	var tween := flash.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.22)
	tween.tween_callback(flash.queue_free)
