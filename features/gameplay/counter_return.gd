extends RefCounted
## A temporary path override, not a second attack AI. All shots still use the
## species' own timing, facing, muzzle, and projectile/release implementation.
var coverage: Node
var blind_grace: float
var window: float
var return_speed: float
var clearance: float
var _blind_time := 0.0
var _visible_time := 0.0
var _needs_window := false
var _returning := false
var _goal := Vector3.INF
var _retry := 0.0

func _init(provider: Node, grace: float, exposure: float, speed: float, hull_radius: float) -> void:
	coverage = provider
	blind_grace = grace
	window = exposure
	return_speed = speed
	clearance = hull_radius

# Recheck at emission: movement or loss of a mount can occur since the last tick.
func may_attack(enemy: Node3D) -> bool:
	if not coverage.can_counter_from(enemy, enemy.global_position):
		_needs_window = true
		_visible_time = 0.0
		return false
	return not _needs_window

# Called only from the actor's own physics step (stationary range targets stay put).
func advance(enemy: Node3D, delta: float) -> bool:
	var position := enemy.global_position
	var visible_now: bool = coverage.can_counter_from(enemy, position)
	if not visible_now:
		_needs_window = true
		_visible_time = 0.0
		_blind_time += delta
		if _blind_time >= blind_grace: _returning = true
	elif _needs_window:
		_visible_time += delta
		if _visible_time >= window and (not _returning or _goal == Vector3.INF or position.distance_to(_goal) < 1.0):
			if _returning: enemy.finish_counter_return()
			_needs_window = false
			_returning = false
			_blind_time = 0.0
			_goal = Vector3.INF
			_retry = 0.0
	if not _returning: return false
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.25
		if _goal == Vector3.INF or not coverage.can_counter_from(enemy, _goal):
			_goal = _pick_goal(enemy)
	# If no living mount has a destination, keep flying the original pattern,
	# disarmed; retry so a later loadout change cannot strand the actor.
	if _goal == Vector3.INF: return false
	var speed := float(enemy.speed) if visible_now else maxf(return_speed, float(enemy.speed))
	var step := speed * float(enemy.interference.movement) * float(enemy.hit_reaction.speed_factor()) * delta
	enemy.global_position = _safe_step(position, _goal, enemy.ship_center, clearance + float(enemy.hit_radius), step)
	var motion := enemy.global_position - position
	enemy._heading = motion.normalized() if motion.length_squared() > 0.000001 else Vector3.ZERO
	var facing: Vector3 = enemy._heading
	# Strafing and support craft keep tracking their target while relocating.
	if "flight_mode" in enemy and (enemy.flight_mode == "hold" or "support_kind" in enemy):
		var target: Dictionary = enemy.target_provider.call(enemy.global_position, enemy._target_key)
		if not target.is_empty(): facing = (Vector3(target.position) - enemy.global_position).normalized()
	if facing.length_squared() > 0.000001:
		enemy.visual.look_at(enemy.visual.global_position + facing, Vector3.FORWARD if absf(facing.y) > 0.99 else Vector3.UP, true)
	return true

func _pick_goal(enemy: Node3D) -> Vector3:
	var selected := Vector3.INF
	var best := INF
	var radius := clearance + float(enemy.hit_radius)
	for point: Vector3 in coverage.counter_waypoints(enemy):
		# A short-range waypoint may be inside the safe shell. Try its
		# near-side projection instead of orbiting an unreachable goal.
		var radial: Vector3 = point - enemy.ship_center
		if radial.length() < radius:
			if radial.is_zero_approx(): continue
			point = enemy.ship_center + radial.normalized() * (radius + 0.1)
		var distance := enemy.global_position.distance_squared_to(point)
		if distance < best and coverage.can_counter_from(enemy, point):
			selected = point
			best = distance
	return selected

# Direct when clear; otherwise approach the hull envelope tangentially, then
# follow the short arc. A far-side spawn needn't orbit at its spawn radius.
func _safe_step(start: Vector3, goal: Vector3, center: Vector3, radius: float, step: float) -> Vector3:
	if start.is_equal_approx(goal) or step <= 0.0: return start
	var radial := start - center
	var r := radial.length()
	if r < radius - 0.001:
		var escape := radial.normalized() if r > 0.001 else Vector3.UP
		return start + escape * minf(step, radius - r)
	var nearest := Geometry3D.get_closest_point_to_segment(center, start, goal)
	if nearest.distance_to(center) >= radius - 0.001: return start.move_toward(goal, step)
	var axis := radial.cross(goal - center)
	if axis.length_squared() < 0.000001: axis = radial.cross(Vector3.UP if absf(radial.normalized().y) < 0.99 else Vector3.RIGHT)
	axis = axis.normalized()
	if r > radius + 0.01:
		var normal := radial / r
		var contact_distance := sqrt(maxf(0.0, r * r - radius * radius))
		var direction := (axis.cross(normal) * radius - normal * contact_distance) / r
		return start + direction * minf(step, contact_distance)
	return center + radial.rotated(axis, minf(step / r, radial.angle_to(goal - center)))
