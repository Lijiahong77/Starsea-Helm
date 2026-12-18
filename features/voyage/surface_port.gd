extends Node3D
## Port art stays in planet space. The approach rig hands the dock to the
## interactive turntable only after arrival; never draw both at the same time.
var layout: Node3D
var approach_dock: Node3D
var sign_plate: Label3D
var work_lamps: Array[Node] = []
var _materials := {}
const FLOOR := -4.85

func _mat(code: String, luminous := false) -> StandardMaterial3D:
	var key := code + str(luminous)
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(code); m.roughness = 0.85
		if luminous: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = m
	return _materials[key]

func box(at: Vector3, dim: Vector3, color: String, lit := false, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var mesh := BoxMesh.new()
	mesh.size = dim; mesh.material = _mat(color, lit); m.mesh = mesh
	parent.add_child(m); m.position = at
	return m

func _build_horizon() -> void:
	# Horizon: connected faceted ridges. Rising altitude reveals the far side of the range.
	# Keep the natural terrain beneath the bottom of the metal well.
	box(Vector3(0,FLOOR-3.0,0), Vector3(2200,2,2200), "96775e")
	for j in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rad := 490.0 + 135.0 * j
		for i in 64:
			var points: Array[Vector3] = []
			for k in [i,i+1]:
				var a:float=TAU*float(k)/64.0
				var dir:=Vector3(sin(a),0,cos(a))
				var crest:=22.0+18.0*cos(5*a)+12.0*sin(13*a)+23.0*j
				points.append(dir*(rad-100.0)+Vector3.UP*(FLOOR-1.0));points.append(dir*rad+Vector3.UP*crest)
			for v in [0,1,2,2,1,3]: st.add_vertex(points[v])
		st.generate_normals();var ridge:=MeshInstance3D.new();ridge.mesh=st.commit()
		var clay:=_mat("946e63" if j==0 else "c3a199").duplicate() as StandardMaterial3D
		clay.cull_mode=BaseMaterial3D.CULL_DISABLED;ridge.material_override=clay;add_child(ridge)

func prepare() -> void:
	if layout: return
	_build_horizon()
	layout = load("res://service_port_c_v01/station_layout.tscn").instantiate(); add_child(layout)
	approach_dock = load("res://service_port_c_v01/dock_layout.tscn").instantiate(); add_child(approach_dock)
	work_lamps = layout.get_node("building_09").find_children("*工作灯*", "MeshInstance3D", true, false)
	var face := layout.get_node("sign_changeable").find_child("SIGN_FACE",true,false) as MeshInstance3D
	sign_plate = Label3D.new(); sign_plate.name="LiveStationName"; sign_plate.font_size=96; sign_plate.pixel_size=0.021
	sign_plate.modulate=Color("fff2bf"); sign_plate.outline_size=4
	face.add_child(sign_plate); sign_plate.position.z=0.015

func set_berth_service(docked: bool, repaired: bool) -> void:
	approach_dock.visible = not docked
	for lamp: MeshInstance3D in work_lamps: lamp.visible = docked and repaired

func identify(stop: int) -> void:
	var names=preload("res://features/voyage/station_panel.gd").CALLSIGNS
	sign_plate.text="%s  /  %02d" % [names[posmod(stop-1,names.size())],stop]
