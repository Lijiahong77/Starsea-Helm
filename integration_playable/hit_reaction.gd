extends RefCounted
## Temporary hit response; no hit may restart a running response or its cooldown.
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://integration_playable/hit_reaction_trial.json"))
var remaining := 0.0
var cooldown := 0.0
var duration := 0.0
var strength := 0.0
var speed_multiplier := 1.0
var posture_degrees := 0.0
var direction := Vector3.ZERO
var active := false

func start(kind: String, position: Vector3, center: Vector3) -> void:
	if cooldown > 0.0 or not data.has(kind):
		return
	var config: Dictionary = data[kind]
	duration = maxf(0.001, float(config.duration))
	remaining = duration
	cooldown = duration + maxf(0.0, float(config.cooldown))
	strength = clampf(float(config.strength), 0.0, 1.0)
	speed_multiplier = maxf(0.0, float(config.speed_multiplier))
	posture_degrees = float(config.get("posture_degrees", 0.0))
	var outward := position - center
	outward.y = 0.0
	outward = outward.normalized() if outward.length_squared() > 0.001 else Vector3.BACK
	direction = Vector3(-outward.z, 0, outward.x) if kind == "interceptor" else outward
	active = true

func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	remaining = maxf(0.0, remaining - delta)
	active = remaining > 0.0

func weight() -> float:
	return sin(PI * (1.0 - remaining / duration)) if active else 0.0

func heading(normal: Vector3) -> Vector3:
	if normal.length_squared() < 0.000001:
		return direction
	var axis := normal.cross(direction)
	if axis.length_squared() < 0.000001:
		axis = Vector3.UP
	return normal.rotated(axis.normalized(), normal.angle_to(direction) * strength * weight()).normalized()

func speed_factor() -> float:
	return lerpf(1.0, speed_multiplier, weight())
