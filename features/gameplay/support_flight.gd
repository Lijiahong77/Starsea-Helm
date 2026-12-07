extends "res://features/gameplay/other_flight.gd"
## Trial candidate: slow lateral orbit; faces target independently of travel.
var support_kind := "jammer"
var orbit_radius := 72.0
var sway_frequency := 0.5
var launch_limit := 4
var launched := 0
var bay_seconds: float
var bay_allowed: Callable
var _bay_elapsed := -1.0
var _bay_lamps: Array[MeshInstance3D] = []
var _bay_leaves: Array[Node3D] = []
var _closed_positions: Array[Vector3] = []
# Half of a 2.246 m child plus clearance on either side, in aircraft space.
const LEAF_TRAVEL := 1.38
var _flight_time := 0.0
# Oldest first; only a launched round advances this aircraft's history.
var jam_shot_order: Array[String] = []
var choose_after_shot := false

func _ready() -> void:
	super._ready()
	if support_kind != "drone_carrier": return
	# Lights sit on the delivered leaves, not on the spawn marker in front of them.
	var strip := BoxMesh.new()
	strip.size = Vector3(0.12, 0.78, 0.1)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color(1.0, 0.76, 0.20)
	strip.material = light
	for side in ["L", "R"]:
		var port := visual.find_child("Drone_Release_" + side, true, false)
		if port == null: continue
		for lip in 2:
			var suffix := ("左库门_" if side == "L" else "右库门_") + ("A" if lip == 0 else "B")
			var leaf := visual.find_child("*" + suffix, true, false) as Node3D
			if not leaf:
				push_error("Carrier art missing hatch leaf: " + suffix)
				return
			_bay_leaves.append(leaf)
			_closed_positions.append(visual.to_local(leaf.global_position))
			var lamp := MeshInstance3D.new()
			lamp.mesh = strip
			lamp.visible = false
			visual.add_child(lamp)
			lamp.position = _closed_positions.back() + Vector3(0, 0, 0.82)
			lamp.reparent(leaf, true)
			_bay_lamps.append(lamp)

func bay_ready() -> bool:
	return _bay_elapsed >= bay_seconds and bay_is_opening()

func bay_is_opening() -> bool:
	return _bay_elapsed >= 0.0 and hp > 0.0 and not is_queued_for_deletion()

func _close_bay() -> void:
	if _bay_elapsed < 0.0: return
	_bay_elapsed = -1.0
	_pose_leaves(0.0)
	for lamp in _bay_lamps: lamp.visible = false

func _pose_leaves(progress: float) -> void:
	for i in _bay_leaves.size():
		var travel := LEAF_TRAVEL * smoothstep(0.0, 1.0, progress) if (i >> 1) == launched % 2 else 0.0
		var offset := Vector3.RIGHT * (travel if (i % 2) == 1 else -travel)
		_bay_leaves[i].global_position = visual.to_global(_closed_positions[i] + offset)

func _advance_bay(step: float) -> void:
	if _timer > bay_seconds or _bay_lamps.size() != 4 or not bay_allowed.is_valid() or not bay_allowed.call():
		_close_bay()
		return
	# The preparation fits inside the normal interval. After cancellation the full
	# readable motion must play again, even if the underlying cooldown is due.
	_bay_elapsed = 0.0 if _bay_elapsed < 0.0 else _bay_elapsed + step
	_pose_leaves(clampf(_bay_elapsed / bay_seconds, 0.0, 1.0))
	for i in 4:
		var lamp := _bay_lamps[i]
		lamp.visible = (i >> 1) == launched % 2

	if _timer <= 0.0 and bay_ready():
		attack_requested.emit(self)
		_timer = attack_interval
		_close_bay()

func _physics_process(delta: float) -> void:
	interference.tick(delta)
	hit_reaction.tick(delta)
	if is_instance_valid(interference_visual):
		interference_visual.visible = interference.remaining > 0.0
	if hp <= 0.0 or not target_provider.is_valid():
		_close_bay()
		return
	if counter_return != null and counter_return.advance(self, delta):
		_close_bay()
		return
	var target: Dictionary = target_provider.call(global_position, "" if choose_after_shot else _target_key)
	choose_after_shot = false
	if target.is_empty():
		_close_bay()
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
	if support_kind == "drone_carrier":
		_advance_bay(delta * interference.attack)
	elif _timer <= 0.0:
		_timer = attack_interval
		attack_requested.emit(self)
