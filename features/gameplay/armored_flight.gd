extends "res://features/gameplay/other_flight.gd"
## Trial shield consumes raw damage first; armor applies only to overflow.
var trial_armor_multiplier := 0.4
signal shield_impact(remaining: float, broken: bool, source: String)
@export var shield_max := 60.0
var shield_hp := 0.0
var shield_visual: MeshInstance3D
var shield_material: ShaderMaterial
var _direct_normal := Vector3.ZERO
var shield_tween: Tween

## Seconds holding aim between short lateral moves. Getting hit may start one earlier.
@export var station_pause := 5.5
@export var traverse_seconds := 1.25
var _pause_left: float
var _traverse_left := 0.0
var _traverse_side := 1.0

func _ready() -> void:
	super._ready()
	_pause_left = station_pause
	shield_hp = maxf(0.0, shield_max)
	if shield_hp > 0.0:
		_create_shield_visual()

func _move_on_station(target: Vector3, move_speed: float, delta: float) -> void:
	super._move_on_station(target, move_speed, delta)
	var radial := global_position - target
	var radius := radial.length()
	if radius < 0.001:
		return
	if _traverse_left <= 0.0:
		if radius > attack_range * hold_distance_fraction + 0.01 and not hit_reaction.active:
			return
		_pause_left -= delta
		if _pause_left > 0.0 and not hit_reaction.active:
			return
		_traverse_left = traverse_seconds
		_traverse_side *= -1.0
	# Follow a short arc at the same range; the nose stays on target while the body moves.
	var normal := radial / radius
	var tangent := Vector3.UP.cross(normal)
	if tangent.length_squared() < 0.001:
		tangent = Vector3.RIGHT.cross(normal)
	var axis := normal.cross(tangent).normalized()
	var step := minf(delta, _traverse_left)
	global_position = target + radial.rotated(axis, _traverse_side * move_speed * step / radius)
	_traverse_left -= step
	if _traverse_left <= 0.0:
		_pause_left = station_pause

func _create_shield_visual() -> void:
	shield_visual = MeshInstance3D.new()
	shield_visual.name = "ArmoredShield"
	var sphere := SphereMesh.new()
	sphere.radius = hit_radius * 1.08
	sphere.height = sphere.radius * 2.0
	shield_visual.mesh = sphere
	# Approximate imported armored silhouette (about 10.5 x 4.84 x 19.33 m).
	shield_visual.scale = Vector3(0.84, 0.48, 1.4)
	shield_material = ShaderMaterial.new()
	shield_material.shader = preload("res://features/gameplay/shield_response.gdshader")
	shield_visual.material_override = shield_material
	visual.add_child(shield_visual)

# Returns the first contact fraction on the rendered ellipsoid, or -1 for a miss.
# Transforming the finite segment into mesh space includes every parent transform.
# A shot starting inside is intercepted immediately rather than tunnelling out.
func shield_segment_hit(start: Vector3, finish: Vector3) -> float:
	if shield_hp <= 0.0 or not is_instance_valid(shield_visual) or not (shield_visual.mesh is SphereMesh):
		return -1.0
	var transform := shield_visual.global_transform
	if absf(transform.basis.determinant()) < 0.000001:
		return -1.0
	var inverse := transform.affine_inverse()
	var origin := inverse * start
	var delta := inverse * finish - origin
	var mesh := shield_visual.mesh as SphereMesh
	var radius := mesh.radius
	var c := origin.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var a := delta.length_squared()
	if a < 0.000000000001:
		return -1.0
	var b := origin.dot(delta)
	var discriminant := b * b - a * c
	if discriminant < 0.0:
		return -1.0
	var t := (-b - sqrt(discriminant)) / a
	return t if t >= 0.0 and t <= 1.0 else -1.0

func take_armored_damage(amount: float, source: String, multiplier: float) -> void:
	_apply_shielded_damage(amount, source, clampf(multiplier, 0.0, 1.0))

func take_trial_damage(amount: float, auto_source := "") -> void:
	_apply_shielded_damage(amount, auto_source, trial_armor_multiplier)

func _apply_shielded_damage(amount: float, source: String, hull_multiplier: float) -> void:
	if hp <= 0.0 or amount <= 0.0:
		return
	var remaining := amount
	var absorbed_shield := false
	if shield_hp > 0.0:
		absorbed_shield = true
		var absorbed := minf(shield_hp, remaining)
		shield_hp = maxf(0.0, shield_hp - absorbed)
		remaining -= absorbed
		_shield_feedback(shield_hp <= 0.0)
		if remaining <= 0.0:
			# Shield impacts still trigger the established hit reaction and HUD cue.
			hit_reaction.start(str(get_meta("enemy_kind", "armored")), global_position, ship_center)
			damaged.emit(hp, false, source)
			shield_impact.emit(shield_hp, shield_hp <= 0.0, source)
			return
	if remaining > 0.0:
		super.take_trial_damage(remaining * hull_multiplier, source)
	if absorbed_shield and hp > 0.0:
		shield_impact.emit(shield_hp, shield_hp <= 0.0, source)

## Direct sweep supplied an actual point. Splash-only damage must not reuse it.
func note_shield_contact(point: Vector3) -> void:
	_direct_normal = shield_visual.to_local(point).normalized()

func _shield_feedback(broken: bool) -> void:
	if not is_instance_valid(shield_visual):
		return
	if is_instance_valid(shield_tween):
		shield_tween.kill()
	shield_material.set_shader_parameter("source_dir", _direct_normal)
	_direct_normal = Vector3.ZERO
	shield_material.set_shader_parameter("broken", broken)
	shield_tween = create_tween()
	if broken:
		shield_tween.set_parallel(true)
		shield_tween.tween_property(shield_visual, "scale", shield_visual.scale * 1.22, 0.36)
		shield_tween.tween_method(func(x:float): shield_material.set_shader_parameter("collapse",x),0.0,1.0,0.36)
		shield_tween.chain().tween_callback(shield_visual.queue_free)
	else:
		shield_material.set_shader_parameter("pulse",0.0)
		shield_tween.tween_method(func(x:float): shield_material.set_shader_parameter("pulse",x),0.0,1.0,0.30)
