extends "res://integration_playable/other_flight.gd"
## Trial shield consumes raw damage first; armor applies only to overflow.
var trial_armor_multiplier := 0.4
signal shield_impact(remaining: float, broken: bool, source: String)
@export var shield_max := 60.0
var shield_hp := 0.0
var shield_visual: MeshInstance3D
var shield_material: StandardMaterial3D
var shield_tween: Tween

func _ready() -> void:
	super._ready()
	shield_hp = maxf(0.0, shield_max)
	if shield_hp > 0.0:
		_create_shield_visual()

func _create_shield_visual() -> void:
	shield_visual = MeshInstance3D.new()
	shield_visual.name = "ArmoredShield"
	var sphere := SphereMesh.new()
	sphere.radius = hit_radius * 1.08
	sphere.height = sphere.radius * 2.0
	shield_visual.mesh = sphere
	# Approximate imported armored silhouette (about 10.5 x 4.84 x 19.33 m).
	shield_visual.scale = Vector3(0.84, 0.48, 1.4)
	shield_material = StandardMaterial3D.new()
	shield_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_material.albedo_color = Color(0.15, 0.8, 1.0, 0.16)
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

func _shield_feedback(broken: bool) -> void:
	if not is_instance_valid(shield_visual):
		return
	if is_instance_valid(shield_tween):
		shield_tween.kill()
	shield_material.albedo_color = Color(0.65, 0.98, 1.0, 0.65 if broken else 0.45)
	shield_tween = create_tween()
	if broken:
		shield_tween.set_parallel(true)
		shield_tween.tween_property(shield_visual, "scale", shield_visual.scale * 1.2, 0.28)
		shield_tween.tween_property(shield_material, "albedo_color:a", 0.0, 0.28)
		shield_tween.chain().tween_callback(shield_visual.queue_free)
	else:
		shield_tween.tween_property(shield_material, "albedo_color:a", 0.16, 0.2)
