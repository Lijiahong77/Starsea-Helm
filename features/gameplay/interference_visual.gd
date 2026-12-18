extends RefCounted
## Whitebox signal disruption: two bright, collision-free rings around the enemy.
static func create(enemy: Node3D, radius: float, on_ship_mount := false) -> Node3D:
	var cue := Node3D.new()
	cue.name = "InterferenceVisual"
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.12, 0.85)
	material.emission_enabled = true
	material.emission = material.albedo_color
	var ring := TorusMesh.new()
	ring.inner_radius = radius * 1.2
	ring.outer_radius = radius * 1.3
	ring.rings = 32
	ring.ring_segments = 6
	ring.material = material
	if on_ship_mount:
		var mount_material := ShaderMaterial.new()
		mount_material.shader = preload("res://features/gameplay/mount_jam.gdshader")
		ring.material = mount_material
	for angle in [0.0, PI / 2.0]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = ring
		mesh.rotation = Vector3(PI / 2.0, angle, 0.0)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cue.add_child(mesh)
	enemy.add_child(cue)
	return cue
