extends RefCounted
## Pure presentation. All distances here are mesh sizes, not collision radii.
const MARK = preload("res://scripts/combat/round_mark.gdshader")
const BODY = preload("res://scripts/combat/round_body.gd")
static var warning: QuadMesh
static var spark_friendly: QuadMesh
static var spark_hostile: QuadMesh

static func _card(size_m: float, ink: Color, impact: bool) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size_m
	var mat := ShaderMaterial.new()
	mat.shader = MARK
	mat.set_shader_parameter("ink", ink)
	mat.set_shader_parameter("impact", impact)
	mesh.material = mat
	return mesh

static func _visual(parent: Node, mesh: Mesh, label: String) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

static func outgoing(parent: Node3D, direction: Vector3, kind: String = "standard") -> MeshInstance3D:
	return BODY.create(parent, kind, direction, "OutgoingTracer")

static func incoming(parent: Node3D, direction: Vector3 = Vector3.FORWARD, jammer: bool = false) -> void:
	# Body is first: the existing jammer factory tints/scales this mesh alone.
	BODY.create(parent, "jammer" if jammer else "hostile", direction, "IncomingBody")
	if warning == null: warning = _card(1.9, Color(1.0, 0.42, 0.12), false)
	_visual(parent, warning, "IncomingDiamond")

static var cutoff_ring: TorusMesh
static func beam_cutoff(muzzle: Node3D) -> void:
	if cutoff_ring == null:
		cutoff_ring = TorusMesh.new()
		cutoff_ring.outer_radius = 0.27
		cutoff_ring.inner_radius = 0.16
		cutoff_ring.rings = 12
		cutoff_ring.ring_segments = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("c6f9e0")
		cutoff_ring.material = mat
	var ring := _visual(muzzle, cutoff_ring, "BeamCutoff")
	ring.position.y = 0.08
	var tween := ring.create_tween()
	tween.tween_property(ring,"scale",Vector3.ONE * 0.02,0.075)
	tween.tween_callback(ring.queue_free)

static func direct_contact(parent:Node, target:Node3D, point:Vector3) -> void:
	if target.has_method("note_shield_contact") and target.shield_hp > 0.0:
		target.note_shield_contact(point)
	else:
		contact(parent,point,false)

static func contact(parent: Node, point: Vector3, hostile: bool) -> void:
	if spark_friendly == null:
		spark_friendly = _card(3.6, Color(1.0,0.69,0.28), true)
		(spark_friendly.material as ShaderMaterial).set_shader_parameter("hull_spark",true)
	if spark_hostile == null: spark_hostile = _card(2.4, Color(1.0,0.52,0.16), true)
	var spark := _visual(parent, spark_hostile if hostile else spark_friendly, "RoundContact")
	spark.top_level = true
	spark.global_position = point
	var tween := spark.create_tween()
	tween.tween_property(spark, "scale", Vector3.ONE * 1.25, 0.055)
	tween.tween_property(spark, "scale", Vector3.ONE * 0.02, 0.12)
	tween.tween_callback(spark.queue_free)
