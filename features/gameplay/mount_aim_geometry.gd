extends RefCounted
## Forward kinematics of the mounted skin. Predict the muzzle after yaw/pitch
## without touching live joints: this is also queried on enemy emission ticks.
var yaw: Node3D
var pitch: Node3D
var muzzle: Node3D
var between: Transform3D
var tip: Vector3
var yaw_offset: Vector3
var pitch_offset: Vector3
var ys: Basis
var ps: Basis
var yr: Vector3
var pr: Vector3

func _init(y: Node3D, p: Node3D, m: Node3D):
	yaw=y; pitch=p; muzzle=m
	between=y.global_transform.affine_inverse()*p.get_parent_node_3d().global_transform
	tip=p.to_local(m.global_position)
	yaw_offset=y.position; pitch_offset=p.position
	ys=Basis.from_scale(y.scale); ps=Basis.from_scale(p.scale)
	yr=y.rotation; pr=p.rotation

func solve(control: Node, key: String, point: Vector3, reach: float) -> Dictionary:
	var world := yaw.get_parent_node_3d().global_transform
	var origin := yaw.global_position
	# Start at the fixed yaw pivot, NOT the lip facing the previous target.
	# Intermediate estimates may cross a stop; only the settled pose may be used.
	for iteration in 8:
		var d := point-origin
		if d.length_squared()<0.000001: return {}
		var y := yr; y.y=atan2(-d.x,-d.z)
		var p := pr; p.x=atan2(d.y,Vector2(d.x,d.z).length())
		var next := world * Transform3D(Basis.from_euler(y,yaw.rotation_order)*ys,yaw_offset) * between * Transform3D(Basis.from_euler(p,pitch.rotation_order)*ps,pitch_offset) * tip
		if next.distance_squared_to(origin)<0.000001:
			var ray := point-next
			if ray.length_squared()>reach*reach: return {}
			var angles: Dictionary=control._aim_angles(key,ray)
			if not angles.is_empty(): angles.origin=next
			return angles
		origin=next
	return {} # No stable firing pose. Don't promise the enemy a counter-shot.
