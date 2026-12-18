extends RefCounted
## A flight pivot keeps gameplay orientation/position separate from GLB installation offsets.
## All dimensions below are metres in the delivered +Z forward, +Y up coordinate system.
const MODELS := {
	"interceptor": preload("res://art_v01/combat/enemy_interceptor.glb"),
	"bomber": preload("res://art_v01/combat/enemy_bomber.glb"),
	"armored": preload("res://art_v01/combat/enemy_armored.glb"),
	"jammer": preload("res://art_v01/combat/enemy_jammer.glb"),
	"drone_carrier": preload("res://art_v01/combat/enemy_drone_carrier.glb"),
	"drone": preload("res://art_v01/combat/enemy_drone.glb")
}
# Center measured vertical extents on the flight pivot. Only the armored visual
# needs a uniform fit: its unscaled B-shell reaches 1.154 shield radii.
const ARMORED_ART_FIT := 0.86
const CENTER_Y := {"interceptor": 0.8575, "bomber": 1.815, "armored": 3.235, "jammer": 2.572, "drone_carrier": 2.120, "drone": 0.403}
# Candidate gameplay ports where no artist-authored marker exists. A visible metal lip
# identifies the working port. The drone port is BELOW its sensor window, not in it.
const PORT := {
	"interceptor": ["Muzzle", Vector3(0, 0.44, 3.18), 0.10],
	"bomber": ["Bomber_Muzzle", Vector3(0, 1.757, 6.60), 0.0],
	"armored": ["Armored_Muzzle", Vector3(0, 2.687, 9.72), 0.0],
	"jammer": ["Jammer_Muzzle", Vector3(0, 2.18, 7.20), 0.14],
	"drone": ["Muzzle", Vector3(0, 0.173, 1.48), 0.047]
}
static func build(kind: String) -> Node3D:
	var pivot := Node3D.new()
	var art: Node3D = MODELS[kind].instantiate()
	art.name = "ArtV01"
	var fit := ARMORED_ART_FIT if kind == "armored" else 1.0
	art.scale *= fit
	art.position.y -= float(CENTER_Y[kind]) * fit
	pivot.add_child(art)
	if kind == "drone_carrier":
		# Width midpoint between real door leaves. The spawned child's tail clears the lip.
		for side in ["L", "R"]:
			_marker(pivot, "Drone_Release_" + side, Vector3(-4.327 if side == "L" else 4.327, 1.858 - CENTER_Y[kind], 7.45))
	else:
		var config: Array = PORT[kind]
		var port := _marker(pivot, config[0], art.transform * Vector3(config[1]))
		if config[2] == 0.0: return pivot # These models already have a visible front rim.
		var lip := MeshInstance3D.new()
		var tube := TorusMesh.new()
		tube.inner_radius = config[2] * 0.5
		tube.outer_radius = config[2]
		tube.rings = 16
		tube.ring_segments = 8
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.38, 0.45, 0.50)
		steel.metallic = 0.6
		tube.material = steel
		lip.mesh = tube
		lip.name = "EmitterLip"
		lip.rotation.x = PI / 2
		port.add_child(lip)
		# Seat the muzzle in the shell; the emitter must not be a floating ring.
		var socket := MeshInstance3D.new()
		var barrel := CylinderMesh.new()
		barrel.top_radius = config[2] * 0.82
		barrel.bottom_radius = barrel.top_radius
		barrel.height = config[2] * 4.0
		barrel.radial_segments = 16
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.055, 0.07, 0.08)
		barrel.material = dark
		socket.mesh = barrel
		socket.name = "EmitterSocket"
		socket.rotation.x = PI / 2
		socket.position.z = -barrel.height * 0.5 - 0.004
		port.add_child(socket)
	return pivot

## Actual carrier release only. Material and tween belong to this child, not
## the shared GLB or the mother; destroying either does not affect its sibling.
static func show_drone_release(visual: Node3D) -> void:
	var art := visual.get_node("ArtV01") as Node3D
	var hull := art as MeshInstance3D
	if hull == null: hull = art.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var light := ShaderMaterial.new()
	light.shader = preload("res://features/enemies/drone_departure.gdshader")
	hull.material_overlay = light
	var fade := hull.create_tween()
	fade.tween_interval(0.70)
	fade.tween_method(func(value: float): light.set_shader_parameter("intensity", value), 1.0, 0.0, 0.55)
	fade.tween_callback(hull.set_material_overlay.bind(null))

static func _marker(parent: Node3D, label: String, at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = at
	parent.add_child(marker)
	return marker
