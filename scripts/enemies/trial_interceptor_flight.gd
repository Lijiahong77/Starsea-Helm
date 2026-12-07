extends Node3D
## 独立试玩实验：接近、绕飞、择机点射、脱离并回到绕飞。

@export var ship_center := Vector3(0, 3, 7)
@export_range(0.1, 100.0, 0.1) var speed := 17.0
@export_range(1.0, 300.0, 0.1) var attack_range := 70.0
@export_range(1.0, 180.0, 1.0) var turn_rate_degrees := 65.0
@export_range(1.0, 45.0, 1.0) var fire_cone_degrees := 12.0
@export_range(0.0, 3.0, 0.1) var aim_time := 0.5
@export_range(0.2, 5.0, 0.1) var burst_time := 2.0
@export_range(0.5, 8.0, 0.1) var retreat_time := 2.5
@export_range(1.0, 80.0, 1.0) var break_distance := 38.0
## 绕飞半径和等待时长为测试值，不等同正式工程 orbit 的参数。
@export_range(35.0, 150.0, 1.0) var orbit_radius := 62.0
@export_range(1.0, 20.0, 0.5) var orbit_duration := 4.0
## 白盒试玩数值；不是正式战斗的数值绑定。
## 试玩：10 点伤害的弹丸命中五发击毁，便于观察绕飞与进攻动作。
@export_range(1.0, 1000.0, 1.0) var max_hp := 50.0
@export_range(0.1, 10.0, 0.1) var hit_radius := 3.0
@export_range(0.2, 10.0, 0.1) var attack_interval := 0.5
signal damaged(remaining_hp: float, destroyed: bool, auto_source: String)
signal attack_requested(enemy: Node3D)

@onready var visual: Node3D = $Interceptor
@onready var hp: float = max_hp
var target_provider: Callable
var counter_return: RefCounted # Set by the playable factory; base scene keeps its own flight.
var phase := "approach"
var _heading := Vector3.ZERO
var _phase_time := 0.0
var _attack_timer := 0.0
var _target_key := ""
var _retreat_heading := Vector3.ZERO
var _orbit_altitude := 0.0
var _turning_in := false # Throttle back to turn into the next run, not away through the boundary.
var interference = preload("res://features/gameplay/interference_status.gd").new()
var interference_visual: Node3D
var hit_reaction = preload("res://features/gameplay/hit_reaction.gd").new()

func apply_interference(duration: float, movement: float, attack: float) -> void:
	interference.apply(duration, movement, attack)
	if interference.remaining > 0.0 and not is_instance_valid(interference_visual):
		interference_visual = preload("res://features/gameplay/interference_visual.gd").create(self, hit_radius)
	if is_instance_valid(interference_visual):
		interference_visual.visible = interference.remaining > 0.0

func _ready() -> void:
	add_to_group("trial_enemies")
	_orbit_altitude = maxf(global_position.y, ship_center.y + 4.0)

func take_trial_damage(amount: float, auto_source := "") -> void:
	if hp <= 0.0 or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if hp > 0.0:
		hit_reaction.start("interceptor", global_position, ship_center)
	damaged.emit(hp, hp <= 0.0, auto_source)
	if hp <= 0.0:
		queue_free()

func _physics_process(delta: float) -> void:
	interference.tick(delta)
	hit_reaction.tick(delta)
	if is_instance_valid(interference_visual):
		interference_visual.visible = interference.remaining > 0.0
	advance(delta)

func advance(delta: float) -> void:
	if hp <= 0.0 or not target_provider.is_valid():
		return
	if counter_return != null and counter_return.advance(self, delta): return
	var target: Dictionary = target_provider.call(global_position, _target_key)
	if target.is_empty():
		return
	_target_key = target.key
	var to_target: Vector3 = target.position - global_position
	var distance := to_target.length()
	var radial := global_position - ship_center
	radial.y = 0.0
	var radius := radial.length()
	var radial_direction := radial.normalized() if radius > 0.001 else Vector3.BACK
	if _heading.length_squared() < 0.000001:
		_heading = -radial_direction
	var desired := to_target.normalized() if distance > 0.001 else _heading
	if phase == "approach":
		# 先进入绕飞环，而不是开场直接朝炮台冲刺。
		var entry := ship_center + radial_direction * orbit_radius
		entry.y = _orbit_altitude
		var to_entry := entry - global_position
		if to_entry.length_squared() > 0.001:
			desired = to_entry.normalized()
	elif phase == "orbit":
		# 切向运动加轻微径向修正，机头沿实际航向，避免原地转炮。
		var tangent := Vector3(-radial_direction.z, 0.0, radial_direction.x)
		var radial_correction := clampf((radius - orbit_radius) / orbit_radius, -1.0, 1.0)
		var height_correction := clampf((_orbit_altitude - global_position.y) / orbit_radius, -0.6, 0.6)
		desired = (tangent - radial_direction * radial_correction * 1.5 + Vector3.UP * height_correction).normalized()
	elif phase == "retreat" and _retreat_heading.length_squared() > 0.000001:
		desired = _retreat_heading
	if hit_reaction.active:
		desired = hit_reaction.heading(desired)
	if desired.length_squared() > 0.000001:
		# 限制转向速度，不能瞬间掉头；180°时选一个稳定的旋转轴。
		var angle := _heading.angle_to(desired)
		if angle > 0.00001:
			var axis := _heading.cross(desired)
			# 接近反向时优先水平掉头，避免细小浮点误差造成垂直扎向船底。
			if axis.length_squared() < 0.000001 or _heading.dot(desired) < -0.98:
				axis = _heading.cross(Vector3.UP)
				if axis.length_squared() < 0.000001:
					axis = _heading.cross(Vector3.RIGHT)
			_heading = _heading.rotated(axis.normalized(), minf(angle, deg_to_rad(turn_rate_degrees) * delta)).normalized()
	# 发射事件读取炮口姿态，必须先更新模型机头，再决定是否开火。
	var up := Vector3.FORWARD if absf(_heading.dot(Vector3.UP)) > 0.99 else Vector3.UP
	visual.look_at(visual.global_position + _heading, up, true)
	var forward_dot := _heading.dot(to_target.normalized()) if distance > 0.001 else -1.0
	var aligned := forward_dot >= cos(deg_to_rad(fire_cone_degrees))
	if _turning_in:
		if not aligned:
			global_position += _heading * speed * 0.25 * interference.movement * delta
			return
		_turning_in = false
	var aimed := distance <= attack_range and aligned
	# 太近且没有对准时先拉开，否则有限转弯半径会绕着目标打转。
	if (phase == "intercept" or phase == "aim") and distance < break_distance + 3.0 and not aimed:
		_start_retreat()
	if phase == "approach":
		if radius <= orbit_radius + 5.0:
			phase = "orbit"
			_phase_time = orbit_duration
	elif phase == "orbit":
		_phase_time -= delta
		if _phase_time <= 0.0:
			phase = "intercept"
			_target_key = ""
	elif phase == "intercept" and aimed:
		phase = "aim"
		_phase_time = aim_time
	elif phase == "aim":
		if not aimed:
			phase = "intercept"
		else:
			_phase_time -= delta
			if _phase_time <= 0.0:
				phase = "burst"
				_phase_time = burst_time
				_attack_timer = 0.0
	elif phase == "burst":
		_phase_time -= delta
		_attack_timer -= delta * interference.attack
		if aimed and _attack_timer <= 0.0:
			_attack_timer = attack_interval
			attack_requested.emit(self)
		if _phase_time <= 0.0 or distance <= break_distance:
			_start_retreat()
	elif phase == "retreat":
		_phase_time -= delta
		if _phase_time <= 0.0:
			phase = "orbit"
			_phase_time = orbit_duration
			_target_key = ""
	# 机头和速度同向；脱离时以有限转向率转向船外，不瞬间掉头。
	global_position += _heading * speed * interference.movement * hit_reaction.speed_factor() * delta

func finish_counter_return() -> void:
	_turning_in = true
	phase = "intercept"
	_target_key = ""

func _start_retreat() -> void:
	phase = "retreat"
	_phase_time = retreat_time
	_retreat_heading = (global_position - ship_center).normalized()
	_retreat_heading.y = 0.0
	_retreat_heading = _retreat_heading.normalized()
	if _retreat_heading.length_squared() < 0.000001:
		_retreat_heading = -_heading
