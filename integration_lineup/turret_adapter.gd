extends Node3D
## Presentation adapter only. Caller owns aiming, firing policy, loadout and timing.
## One instance per original Base; call sync_joints() after the gameplay aim changes.
const IDS := ["point_defense", "rapid", "heavy", "spread", "anti_air", "anti_armor", "area", "lance"]
const ASSET_DIR := "res://integration_lineup/assets/turrets/"

var model_id := ""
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
	return true

func install(id: String) -> bool:
	if original_base == null or not id in IDS:
		return false
	# Load before removing old art: failure leaves previous presentation intact.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ASSET_DIR + id + ".glb", state) != OK:
		return false
	var candidate := document.generate_scene(state) as Node3D
	if candidate == null:
		return false
	var new_yaw := candidate.find_child(id + "_Yaw", true, false) as Node3D
	var new_pitch := candidate.find_child(id + "_Pitch", true, false) as Node3D
	var names: Array = [id + "_Muzzle"]
	if id in ["rapid", "spread"]:
		names = [id + "_Muzzle1", id + "_Muzzle2", id + "_Muzzle3"]
	elif id == "anti_air":
		names = [id + "_Muzzle_L", id + "_Muzzle_R"]
	var new_muzzles: Array[Node3D] = []
	for marker_name in names:
		var marker := candidate.find_child(marker_name, true, false) as Node3D
		if marker == null:
			candidate.free()
			return false
		new_muzzles.append(marker)
	if new_yaw == null or new_pitch == null:
		candidate.free()
		return false
	if model != null:
		remove_child(model)
		model.queue_free()
	else:
		_hide_original_meshes(original_base)
	model = candidate
	model_id = id
	yaw_joint = new_yaw
	pitch_joint = new_pitch
	muzzles = new_muzzles
	add_child(model)
	sync_joints()
	return true

func _hide_original_meshes(node: Node) -> void:
	if node == self:
		return
	if node is MeshInstance3D:
		_hidden.append({"node": node, "visible": node.visible})
		node.visible = false
	for child in node.get_children():
		_hide_original_meshes(child)

func uninstall() -> void:
	if _legacy_muzzle_overridden and is_instance_valid(original_muzzle):
		original_muzzle.transform = _original_muzzle_transform
	_legacy_muzzle_overridden = false
	if model != null:
		remove_child(model)
		model.queue_free()
	model = null
	model_id = ""
	yaw_joint = null
	pitch_joint = null
	muzzles.clear()
	for entry in _hidden:
		if is_instance_valid(entry.node):
			entry.node.visible = entry.visible
	_hidden.clear()

func _exit_tree() -> void:
	uninstall()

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
