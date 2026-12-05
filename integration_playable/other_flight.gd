extends "res://integration_enemy/other_flight.gd"
# Compatibility for the existing automatic turret's velocity estimate.
var _heading := Vector3.ZERO
func _physics_process(delta: float) -> void:
	var before := global_position
	super._physics_process(delta)
	var motion := global_position - before
	_heading = motion.normalized() if motion.length_squared() > 0.000001 else Vector3.ZERO
