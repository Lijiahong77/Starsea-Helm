extends RefCounted
## Ship-relative bearings, never screen-relative and never inferred from a target socket.
const BEARINGS := ["舰首", "左舷", "右舷", "上方", "舰尾", "下方"]
const TYPES := {"jammer":"干扰机", "drone_carrier":"母机", "armored":"重甲", "bomber":"轰炸机", "interceptor":"拦截机", "drone":"子机"}

static func bearing(offset: Vector3) -> String:
	if absf(offset.y) > maxf(absf(offset.x), absf(offset.z)):
		return "上方" if offset.y > 0 else "下方"
	if absf(offset.x) > absf(offset.z): return "左舷" if offset.x < 0 else "右舷"
	return "舰首" if offset.z < 0 else "舰尾"

static func scan(ship: Node3D, enemies: Node, live: Dictionary, tactical: bool) -> Dictionary:
	var by_side := {}
	var noteworthy := tactical
	var open_bays := {}
	for enemy: Node3D in enemies.get_children():
		if not live.has(enemy.get_instance_id()) or enemy.is_queued_for_deletion(): continue
		var kind := str(enemy.get_meta("enemy_kind", ""))
		if enemy.get_meta("drone_surrogate", false): kind = "drone"
		if not TYPES.has(kind): continue
		noteworthy = noteworthy or kind != "interceptor"
		var side := bearing(ship.to_local(enemy.global_position) - Vector3(0, 0, 7))
		if kind == "drone_carrier" and enemy.bay_is_opening(): open_bays[side] = true
		if not by_side.has(side): by_side[side] = {}
		by_side[side][kind] = true
	var summaries: Dictionary = {}
	var rows := PackedStringArray()
	for side in BEARINGS:
		if not by_side.has(side): continue
		if open_bays.has(side):
			# Reserve this short row for the live action; the sidebar cannot fit
			# a long action plus two names. The suffix preserves mixed-contact info.
			summaries[side] = "母机正在开舱%s" % (" · 混编" if by_side[side].size() > 1 else "")
			rows.append("%s　%s" % [side,summaries[side]])
			continue
		var kinds := PackedStringArray()
		for kind in TYPES:
			if by_side[side].has(kind): kinds.append(TYPES[kind])
		# A compact monitor index, not a duplicate enemy roster. Flag omitted types explicitly.
		var brief := "、".join(kinds.slice(0, 2)) + ("等" if kinds.size() > 2 else "")
		summaries[side] = brief
		rows.append("%s　%s" % [side, brief])
	return {"sides": summaries, "overview": "" if rows.is_empty() or not noteworthy else "\n\n当前接触\n" + "\n".join(rows)}

static func describe(ship: Node3D, enemies: Node, live: Dictionary, tactical: bool) -> String:
	return scan(ship,enemies,live,tactical).overview
