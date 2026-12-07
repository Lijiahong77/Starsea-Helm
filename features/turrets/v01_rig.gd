extends RefCounted
## Root-space art measurements (metres, +Y up, -Z forward). The two token lists
## describe shoe and carriage; remaining armour, labels and barrel details elevate.
## Counts detect changed GLB structure instead of partially mounting a new export.
const TYPES := {
	"point_defense": {
		"art": preload("res://art_v01/combat/turret_02_point_defense.glb"),
		"rig": preload("res://features/turrets/assets/turrets/point_defense.glb"),
		"fixed": ["底层", "下座表面", "内缩暗层"],
		"yaw": ["上层", "上座表面", "侧托 ·", "中央暗托"],
		"counts": Vector3i(18, 32, 43), "axis": Vector3(0, 1.025, -0.032),
		"ends": [Vector3(0, 1.071, -1.779)],
	},
	"rapid": {
		"art": preload("res://art_v01/combat/turret_03_rapid.glb"),
		"rig": preload("res://features/turrets/assets/turrets/rapid.glb"),
		"fixed": ["下裙", "下层多面", "两层之间"],
		"yaw": ["上裙", "上层折面", "上表面内盘", "托架 ·", "下侧 ·", "检修钉", "肩托 ·"],
		"counts": Vector3i(18, 28, 37), "axis": Vector3(0, 0.923, 0.035),
		"ends": [Vector3(-0.144, 0.966, -2.03), Vector3(0.144, 0.966, -2.03), Vector3(0, 1.215, -2.03)],
	},
	"heavy": {
		"art": preload("res://art_v01/combat/turret_04_heavy.glb"),
		"rig": preload("res://features/turrets/assets/turrets/heavy.glb"),
		"fixed": ["外扩底盘", "底盘边片", "内收层"],
		"yaw": ["上层冠环", "托 ·", "圆盖 ·", "轴盖 ·", "侧盖 ·"],
		"counts": Vector3i(18, 17, 39), "axis": Vector3(0, 0.856, -0.035),
		"ends": [Vector3(0, 1.202, -1.956)],
	},
	"spread": {
		"art": preload("res://art_v01/combat/turret_05_spread.glb"),
		"rig": preload("res://features/turrets/assets/turrets/spread.glb"),
		"fixed": ["下层边面", "下座", "夹层"],
		"yaw": ["上层边面", "上座", "托架 ·", "侧盖锁点"],
		"counts": Vector3i(18, 33, 44), "axis": Vector3(0, 0.842, 0.0035),
		"ends": [Vector3(-0.6, 1.475, -1.353), Vector3(0, 1.475, -1.51), Vector3(0.6, 1.475, -1.353)],
	},
	"anti_air": {
		"art": preload("res://art_v01/combat/turret_06_anti_air.glb"),
		"rig": preload("res://features/turrets/assets/turrets/anti_air.glb"),
		"fixed": ["低折面下盘", "内收暗夹层"],
		"yaw": ["二层承台", "叉臂 ·", "中央浅锥面", "中心暗饰片", "内侧圆形", "单枚珐琅", "圆盖边座", "外侧仪表弧", "短刻", "读数环底"],
		"counts": Vector3i(2, 35, 27), "axis": Vector3(0, 0.997, 0.016),
		"ends": [Vector3(-0.514, 1.972, -1.8798), Vector3(0.514, 1.972, -1.8798)],
	},
	"anti_armor": {
		"art": preload("res://art_v01/combat/turret_07_anti_armor.glb"),
		"rig": preload("res://features/turrets/assets/turrets/anti_armor.glb"),
		"fixed": ["下盘", "底盘内收"],
		"yaw": ["上盘", "圆盖 ·", "托 ·"],
		"counts": Vector3i(14, 11, 35), "axis": Vector3(0, 0.914, 0.032),
		"ends": [Vector3(0, 1.08, -2.852)],
	},
	"area": {
		"art": preload("res://art_v01/combat/turret_08_area.glb"),
		"rig": preload("res://features/turrets/assets/turrets/area.glb"),
		"fixed": ["坡面宽底盘", "两层之间"],
		"yaw": ["上层折缘盘", "中心盘", "内圈浅锥盖", "圆座", "深色环", "折面支座"],
		"counts": Vector3i(2, 11, 19), "axis": Vector3(0, 0.876, -0.009),
		"ends": [Vector3(0, 1.28, -1.7512)],
	},
	"lance": {
		"art": preload("res://art_v01/combat/turret_09_lance.glb"),
		"rig": preload("res://features/turrets/assets/turrets/lance.glb"),
		"fixed": ["多面下座", "内收环"],
		"yaw": ["上盘", "独立肩托", "托脚过渡", "中心盘", "内侧支承", "圆座", "外圈"],
		"counts": Vector3i(2, 13, 40), "axis": Vector3(0, 0.854, -0.02),
		"ends": [Vector3(0, 1.283, -2.897)],
	},
}

static func matches(label: String, tokens: Array) -> bool:
	for token: String in tokens:
		if token in label: return true
	return false

static func build(id: String) -> Dictionary:
	if not TYPES.has(id): return {}
	var data: Dictionary = TYPES[id]
	var skin: Node3D = data.art.instantiate()
	var rig: Node3D = data.rig.instantiate()
	var yaw := rig.find_child(id + "_Yaw", true, false) as Node3D
	var pitch := rig.find_child(id + "_Pitch", true, false) as Node3D
	var markers: Array[Node3D] = []
	var suffixes := ["Muzzle"]
	if id in ["rapid", "spread"]: suffixes = ["Muzzle1", "Muzzle2", "Muzzle3"]
	elif id == "anti_air": suffixes = ["Muzzle_L", "Muzzle_R"]
	for suffix: String in suffixes:
		var marker := rig.find_child(id + "_" + suffix, true, false) as Node3D
		if marker: markers.append(marker)
	if yaw == null or pitch == null or markers.size() != data.ends.size():
		rig.free(); skin.free(); return {}
	# Reuse the real control hierarchy and named launch nodes, not the prototype meshes.
	for old: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		old.free()
	var pieces := skin.get_children() # v01 exports all visible meshes as root siblings.
	yaw.owner = null
	pitch.owner = null
	for marker in markers: marker.owner = null
	yaw.reparent(skin, false)
	rig.free()
	pitch.position = data.axis - yaw.position
	# The AA rest mesh AND donor pitch start elevated by 20°. Express that art in
	# the pitch joint's local space once; runtime pitch remains absolute on every slot.
	var pitch_rest := yaw.transform * pitch.transform
	var counts := Vector3i.ZERO
	for piece in pieces:
		if not piece is MeshInstance3D: continue
		piece.owner = null
		if matches(piece.name, data.fixed):
			counts.x += 1
		elif matches(piece.name, data.yaw):
			var local := yaw.transform.affine_inverse() * (piece as Node3D).transform
			piece.reparent(yaw, false)
			piece.transform = local
			counts.y += 1
		else:
			var local := pitch_rest.affine_inverse() * (piece as Node3D).transform
			piece.reparent(pitch, false)
			piece.transform = local
			counts.z += 1
	if counts != data.counts:
		push_error("Turret art groups changed: %s %s vs %s" % [id, counts, data.counts])
		skin.free(); return {}
	# Order is the legacy marker's spatial identity, not Chinese left/right labels.
	for i in markers.size():
		markers[i].position = pitch_rest.affine_inverse() * Vector3(data.ends[i])
	return {"model": skin, "yaw": yaw, "pitch": pitch, "muzzles": markers}
