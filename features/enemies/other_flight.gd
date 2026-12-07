extends Node3D
## Independent strike/hold candidate; all numeric values are trial tuning.
signal damaged(remaining_hp: float, destroyed: bool, auto_source: String)
signal attack_requested(enemy: Node3D)
@export var ship_center := Vector3(0, 3, 7)
@export var speed := 14.0
@export var attack_range := 130.0
@export var retreat_range := 160.0
@export var pass_distance := 35.0
@export var fire_cone_degrees := 35.0
@export var attack_interval := 1.0
@export var max_hp := 80.0
@export var hit_radius := 5.0
@export var flight_mode := "strike_retreat"
@export var hold_distance_fraction := 0.8
var hp: float
var target_provider: Callable
var counter_return: RefCounted # Set by the playable factory; base scene keeps its own flight.
var _target_key := ""
var _pass_point := Vector3.ZERO
var _entry := Vector3.ZERO
var _exit_direction := Vector3.ZERO
var _run_out := false
var _side := 1.0
var _timer := 0.0
var visual: Node3D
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
	hp = max_hp
	visual = get_node("Visual")
	add_to_group("trial_enemies")
	_plan_run(1.0)

func take_trial_damage(amount: float, auto_source := "") -> void:
	if hp <= 0.0 or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if hp > 0.0:
		hit_reaction.start(str(get_meta("enemy_kind", "bomber")), global_position, ship_center)
	damaged.emit(hp, hp <= 0.0, auto_source)
	if hp <= 0.0:
		queue_free()

func finish_counter_return() -> void:
	if flight_mode == "strike_retreat": _plan_run(-_side)

func _plan_run(side: float) -> void:
	_side = side
	var direction := (ship_center - global_position).normalized()
	if direction.length_squared() < 0.000001:
		direction = Vector3.FORWARD
	var perpendicular := direction.cross(Vector3.UP)
	if perpendicular.length_squared() < 0.000001:
		perpendicular = Vector3.RIGHT
	_pass_point = ship_center + perpendicular.normalized() * pass_distance * side
	# A run replanned close to the bow can cut through it on the way to an
	# otherwise safe pass point. Lift only the intersecting leg over the hull.
	if counter_return != null and flight_mode == "strike_retreat":
		var hull := AABB(Vector3(-10.88, -4.71, -18.8), Vector3(22.27, 11.56, 37.31)).grow(hit_radius)
		if not hull.has_point(global_position):
			for adjustment in range(12):
				if not hull.intersects_segment(global_position, _pass_point): break
				_pass_point.y += maxf(hit_radius, 1.0)
	_entry = global_position
	_run_out = false

func _physics_process(delta: float) -> void:
	interference.tick(delta)
	var reaction_was_active: bool = hit_reaction.active
	hit_reaction.tick(delta)
	if reaction_was_active and not hit_reaction.active and flight_mode == "strike_retreat":
		_plan_run(-_side)
	if is_instance_valid(interference_visual):
		interference_visual.visible = interference.remaining > 0.0
	if hp <= 0.0 or not target_provider.is_valid():
		return
	if counter_return != null and counter_return.advance(self, delta): return
	var move_speed: float = speed * interference.movement * hit_reaction.speed_factor()
	var heading := Vector3.ZERO
	if flight_mode == "strike_retreat" and hit_reaction.active:
		var normal := _exit_direction if _run_out else (_pass_point - global_position).normalized()
		heading = hit_reaction.heading(normal)
		global_position += heading * move_speed * delta
	elif flight_mode == "strike_retreat":
		if _run_out:
			heading = _exit_direction
			global_position += heading * move_speed * delta
			if global_position.distance_to(ship_center) >= retreat_range:
				_plan_run(-_side)
		else:
			var to_pass := _pass_point - global_position
			heading = to_pass.normalized()
			if to_pass.length() <= move_speed * delta:
				global_position = _pass_point
				_exit_direction = (_pass_point - _entry).normalized()
				_run_out = true
			else:
				global_position += heading * move_speed * delta
	var target: Dictionary = target_provider.call(global_position, _target_key)
	if target.is_empty():
		return
	_target_key = target.key
	var toward: Vector3 = target.position - global_position
	if flight_mode == "hold":
		_move_on_station(target.position, move_speed, delta)
		toward = target.position - global_position
		heading = toward.normalized()
	if heading.length_squared() > 0.000001:
		var up := Vector3.FORWARD if absf(heading.dot(Vector3.UP)) > 0.99 else Vector3.UP
		visual.look_at(visual.global_position + heading, up, true)
		if hit_reaction.active and hit_reaction.posture_degrees != 0.0:
			visual.rotate_object_local(Vector3.FORWARD, deg_to_rad(hit_reaction.posture_degrees) * hit_reaction.weight())
	_timer -= delta * interference.attack
	if _timer <= 0.0 and toward.length() <= attack_range and heading.dot(toward.normalized()) >= cos(deg_to_rad(fire_cone_degrees)):
		_timer = attack_interval
		attack_requested.emit(self)

func _move_on_station(target: Vector3, move_speed: float, delta: float) -> void:
	var toward := target - global_position
	var approach := maxf(0.0, toward.length() - attack_range * hold_distance_fraction)
	global_position += toward.normalized() * minf(approach, move_speed * delta)
