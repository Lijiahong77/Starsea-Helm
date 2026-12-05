extends "res://integration_playable/other_flight.gd"
## Trial candidate: slow lateral orbit; faces target independently of travel.
var support_kind := "jammer"
var orbit_radius := 72.0
var sway_frequency := 0.5
var launch_limit := 4
var launched := 0
var _flight_time := 0.0

func _physics_process(delta: float) -> void:
	interference.tick(delta)
	hit_reaction.tick(delta)
	if is_instance_valid(interference_visual):
		interference_visual.visible = interference.remaining > 0.0
	if hp <= 0.0 or not target_provider.is_valid():
		return
	var target: Dictionary = target_provider.call(global_position, _target_key)
	if target.is_empty():
		return
	_target_key = target.key
	var radial := global_position - ship_center
	radial.y = 0.0
	var r := maxf(radial.length(), 0.01)
	var outward := radial.normalized() if radial.length_squared() > 0.001 else Vector3.BACK
	var tangent := Vector3(-outward.z, 0, outward.x)
	_flight_time += delta
	var lateral := sin(_flight_time * sway_frequency) if support_kind == "jammer" else 1.0
	var desired := (tangent * lateral - outward * clampf((r - orbit_radius) / orbit_radius, -1.0, 1.0)).normalized()
	if hit_reaction.active:
		desired = hit_reaction.heading(desired)
	_heading = desired
	global_position += desired * speed * interference.movement * hit_reaction.speed_factor() * delta
	var toward: Vector3 = target.position - global_position
	if toward.length_squared() > 0.001:
		var up := Vector3.FORWARD if absf(toward.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
		visual.look_at(visual.global_position + toward, up, true)
	_timer -= delta * interference.attack
	if _timer <= 0.0 and (support_kind != "drone_carrier" or launched < launch_limit):
		_timer = attack_interval
		attack_requested.emit(self)
