extends RefCounted
## A report belongs to the completed encounter, never to the editable fitting screen.
const SIDES := {"port": "左舷", "starboard": "右舷", "dorsal": "顶部"}
const CONDITIONS := {"lost":"失守", "damaged":"受损", "jammed":"干扰", "intact":"无损", "empty":"空槽"}
const KINDS := {"interceptor":"拦截机", "bomber":"轰炸机", "armored":"重甲机", "jammer":"干扰机", "drone_carrier":"无人机母机"}
const DIRECTIONS := {"front":"前方", "port":"左舷", "starboard":"右舷", "dorsal":"上方"}

static func snapshot(main_variant: String, slots: Dictionary, hp: Dictionary) -> Dictionary:
	var rows := {"main": {"name":"主炮", "model":main_variant, "start_hp":float(hp.main), "jammed":false}}
	for side: String in SIDES:
		for index in 2:
			var key := "%s_%d" % [side, index]
			var model := str(slots[key].variant)
			rows[key] = {"name":"%s %d 号" % [SIDES[side], index + 1], "model":model, "start_hp":float(hp.get(key, 0.0)) if not model.is_empty() else 0.0, "jammed":false}
	return rows

static func finish(start: Dictionary, hp: Dictionary) -> Dictionary:
	var rows := start.duplicate(true)
	for key in rows:
		var row: Dictionary = rows[key]
		row.end_hp = float(hp.get(key, 0.0)) if not row.model.is_empty() else 0.0
		if row.model.is_empty(): row.status = "empty"
		elif row.end_hp <= 0.0: row.status = "lost"
		elif row.end_hp < row.start_hp: row.status = "damaged"
		elif row.jammed: row.status = "jammed"
		else: row.status = "intact"
	return rows

static func describe(rows: Dictionary) -> String:
	var lines := PackedStringArray()
	for state: String in CONDITIONS:
		var mounts := PackedStringArray()
		for row: Dictionary in rows.values():
			if row.status != state: continue
			var name_: String = row.name
			if state == "damaged": name_ += "（%.0f/%.0f）" % [row.end_hp, row.start_hp]
			if row.jammed and state != "jammed": name_ += "（曾受干扰）"
			mounts.append(name_)
		if not mounts.is_empty(): lines.append("%s　%s" % [CONDITIONS[state], "、".join(mounts)])
	return "\n".join(lines)

static func technician_line(rows: Dictionary) -> String:
	var count := 0
	var example: Dictionary = {}
	for row: Dictionary in rows.values():
		if row.status not in ["lost", "damaged"]: continue
		count += 1
		if example.is_empty() or (row.status == "lost" and example.status != "lost"):
			example = row
	if count == 0: return "炮组都完好，这趟无需维修。"
	var arrival := ("%s送来时已经停摆" if example.status == "lost" else "%s的炮架送来时有损伤") % example.name
	if count == 1: return arrival + "，已经修好了。"
	var spoken := ["", "一", "两", "三", "四", "五", "六", "七"]
	return arrival + "。这趟要修的%s门炮，都修好了。" % (spoken[count] if count < spoken.size() else str(count))

static func forecast(wave: Dictionary) -> String:
	if wave.is_empty(): return "未能确认下段接触。"
	var kinds := PackedStringArray()
	for kind: String in KINDS:
		if int(wave.get(kind, 0)) > 0: kinds.append(KINDS[kind])
	# Only the first identifiable extra group gets a bearing. Its spawn side is not its target.
	var contact := "未确认额外来袭方位。"
	for group: Dictionary in wave.tactical.get("recipe", {}).get("groups", []):
		if KINDS.has(group.kind) and DIRECTIONS.has(group.direction):
			contact = "额外接触：%s发现%s。" % [DIRECTIONS[group.direction], KINDS[group.kind]]
			break
	return "识别到%s。%s" % ["、".join(kinds) if not kinds.is_empty() else "未知型号", contact]
