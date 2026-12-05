extends RefCounted
## Trial: hits refresh duration and replace multipliers, never multiply them together.
var remaining := 0.0
var movement := 1.0
var attack := 1.0

func apply(duration: float, movement_multiplier: float, attack_multiplier: float) -> void:
	remaining = maxf(0.0, duration)
	movement = clampf(movement_multiplier, 0.0, 1.0) if remaining > 0.0 else 1.0
	attack = clampf(attack_multiplier, 0.0, 1.0) if remaining > 0.0 else 1.0

func tick(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		movement = 1.0
		attack = 1.0
