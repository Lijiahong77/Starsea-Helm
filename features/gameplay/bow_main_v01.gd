extends RefCounted
## Bind the saved voyage pose (or build in neutral for the whitebox bench). Original controls drive
## every mesh and the live +Y marker directly; no frame-end synchronization.
const SKIN := preload("res://art_v01/combat/turret_01_bow_main.glb")
const END_CAP := "短宽端环 · 封闭暗面"
const SHOULDER_L := "左宽肩圆盖"
const SHOULDER_R := "右宽肩圆盖"
const FIXED := ["外扩多面底裙", "底裙内收暗边"]
const TURNING := ["上盘双折唇", "内盘", "高门架", "脚部", "凹面内", "宽肩圆盖", "外盖同心肩线", "内侧深色间隙", "内圈亮边", "小中心面", "暖灰隔肩", "暗槽"]

static func install(yaw: Node3D, pitch: Node3D, muzzle: Node3D) -> bool:
	var base := yaw.get_parent() as MeshInstance3D
	if not base: return false
	var skin := base.get_node_or_null("BowArt") as Node3D
	var authored := skin != null
	if not authored: skin = SKIN.instantiate() as Node3D
	var cap := skin.find_child(END_CAP, true, false) as MeshInstance3D
	var left := skin.find_child(SHOULDER_L, true, false) as Node3D
	var right := skin.find_child(SHOULDER_R, true, false) as Node3D
	var pieces := skin.find_children("*", "MeshInstance3D", true, false)
	if not cap or not left or not right or pieces.size() != 66:
		if not authored: skin.free()
		return false
	var old_yaw := yaw.basis
	var old_pitch := pitch.basis
	if not authored:
		yaw.basis = Basis.IDENTITY
		pitch.basis = Basis.IDENTITY
		# Base is itself a whitebox mesh and Main_Barrel owns Main_Muzzle. Suppress
		# only their rendering, not the visibility of the whole descendant branch.
		base.layers = 0
		for original: MeshInstance3D in base.find_children("*", "MeshInstance3D", true, false):
			original.layers = 0
		base.add_child(skin)
		skin.scale = Vector3.ONE / base.scale # source GLB is already measured in metres
		# Seat the existing pitch joint on the real trunnion axis. Main_Yaw (the
		# targetable mount) and Main_Base keep their ship transforms.
		pitch.global_position = (left.global_position + right.global_position) * 0.5
		var bounds: AABB = (skin.global_transform.affine_inverse() * cap.global_transform) * cap.get_aabb()
		var exit := bounds.get_center()
		exit.z = bounds.position.z # lip plane, not the recessed dark face or the mesh origin
		muzzle.global_position = skin.to_global(exit)
	for piece: MeshInstance3D in pieces:
		var joint: Node3D = pitch
		if String(piece.name) in FIXED:
			joint = base
		else:
			for label: String in TURNING:
				if label in String(piece.name):
					joint = yaw
					break
		if joint != base or not authored:
			piece.reparent(joint, true)
	if not authored: skin.free()
	yaw.basis = old_yaw
	pitch.basis = old_pitch
	return true
