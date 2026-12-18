extends Node3D
## Presentation adapter only. Caller owns aiming, firing policy, loadout and timing.
## One instance per original Base; call sync_joints() after the gameplay aim changes.
const IDS := ["point_defense", "rapid", "heavy", "spread", "anti_air", "anti_armor", "area", "lance"]
const SKIN = preload("res://features/turrets/v01_rig.gd")

var model_id := ""
# Keep the authored default off-tree while a different model occupies this socket.
var _authored := {}
var original_base: Node3D
var original_yaw: Node3D
var original_pitch: Node3D
var original_muzzle: Node3D
var model: Node3D
var yaw_joint: Node3D
var pitch_joint: Node3D
var muzzles: Array[Node3D] = []
var _hidden: Array[Dictionary] = []
var _original_muzzle_transform: Transform3D
var _legacy_muzzle_overridden := false

func bind_slot(ship: Node, sector: String, slot: int) -> bool:
	if original_base != null or not sector in ["port", "starboard", "dorsal"] or slot < 0 or slot > 1:
		return false
	var prefix: String = {"port": "Port", "starboard": "Starboard", "dorsal": "Dorsal"}[sector]
	var suffix := "_001" if slot == 1 else ""
	var base := ship.find_child(prefix + "_Base" + suffix, true, false) as Node3D
	var yaw := ship.find_child(prefix + "_Yaw" + suffix, true, false) as Node3D
	var pitch := ship.find_child(prefix + "_Pitch" + suffix, true, false) as Node3D
	var muzzle := ship.find_child(prefix + "_Muzzle" + suffix, true, false) as Node3D
	if base == null or yaw == null or pitch == null or muzzle == null:
		return false
	original_base = base
	original_yaw = yaw
	original_pitch = pitch
	original_muzzle = muzzle
	base.add_child(self)
	var saved := base.get_node_or_null("DefaultPointDefense") as Node3D
	if saved:
		var turn := saved.get_node("point_defense_Yaw") as Node3D
		var tilt := turn.get_node("point_defense_Pitch") as Node3D
		var tip := tilt.get_node("point_defense_Muzzle") as Node3D
		var ends: Array[Node3D] = [tip]
		var data: Dictionary = SKIN.TYPES.point_defense
		# The scene stores the GLB in its fitted pose. Keep those world poses when
		# attaching its existing mesh objects to the existing authored drivers.
		for piece in saved.get_children():
			if not piece is MeshInstance3D or SKIN.matches(piece.name, data.fixed): continue
			piece.reparent(turn if SKIN.matches(piece.name, data.yaw) else tilt, true)
		_authored = {"model": saved, "yaw": turn, "pitch": tilt, "muzzles": ends}
		base.remove_child(saved)
	return true

func install(id: String) -> bool:
	if original_base == null or not id in IDS:
		return false
	# Build off-tree: an incomplete import can never replace the current gun.
	if model != null and model_id == id: return true
	var use_authored := id == "point_defense" and not _authored.is_empty()
	var next := _authored if use_authored else SKIN.build(id)
	if next.is_empty(): return false
	if model != null:
		remove_child(model)
		if model != _authored.get("model"): model.queue_free()
	else:
		_hide_original_meshes(original_base)
	model = next.model
	# The imported shoe starts at its sole. Seat it on the old base underside.
	if not use_authored and original_base is MeshInstance3D:
		model.position.y += (original_base as MeshInstance3D).get_aabb().position.y
	model_id = id
	yaw_joint = next.yaw
	pitch_joint = next.pitch
	muzzles = next.muzzles
	add_child(model)
	sync_joints()
	return true

func _hide_original_meshes(node: Node) -> void:
	if node == self:
		return
	if node is MeshInstance3D:
		# A ship Base is itself a mesh and also owns this adapter. Hiding the
		# node would hide the skin as well. Mask only the old draw instance.
		_hidden.append({"node": node, "layers": node.layers})
		node.layers = 0
	for child in node.get_children():
		_hide_original_meshes(child)

func uninstall() -> void:
	if _legacy_muzzle_overridden and is_instance_valid(original_muzzle):
		original_muzzle.transform = _original_muzzle_transform
	_legacy_muzzle_overridden = false
	if model != null:
		remove_child(model)
		if model != _authored.get("model"): model.queue_free()
	model = null
	model_id = ""
	yaw_joint = null
	pitch_joint = null
	muzzles = []
	for entry in _hidden:
		if is_instance_valid(entry.node):
			entry.node.layers = entry.layers
	_hidden.clear()

func _exit_tree() -> void:
	uninstall()
	if not _authored.is_empty():
		_authored.model.free()
		_authored.clear()

func sync_joints() -> void:
	if model == null:
		return
	# Both new art and the trial use +Y yaw / +X pitch. Absolute pitch is
	# intentional: anti_air is authored at +20 degrees in its rest pose.
	yaw_joint.rotation.y = original_yaw.rotation.y
	pitch_joint.rotation.x = original_pitch.rotation.x

func sync_legacy_muzzle(index: int) -> bool:
	# Invoke immediately after sync_joints and before the old firing function.
	# The old trial expects local +Y; this bridge maps it to the art's -Z.
	var pose := muzzle_pose(index)
	if pose.is_empty():
		return false
	if not _legacy_muzzle_overridden:
		_original_muzzle_transform = original_muzzle.transform
		_legacy_muzzle_overridden = true
	var direction: Vector3 = pose.direction
	original_muzzle.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)), pose.position)
	return true

func muzzle_pose(index: int) -> Dictionary:
	# Explicit index required: multiple visible openings do not imply a salvo.
	if index < 0 or index >= muzzles.size():
		return {}
	var marker := muzzles[index]
	return {"node": marker, "position": marker.global_position, "direction": -marker.global_basis.z.normalized(), "model_id": model_id, "index": index}
