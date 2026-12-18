extends RefCounted
## Read-only comparisons: neither previews nor repeated station visits change a fitting.
static func preview(key: String, current: Dictionary, candidate: Dictionary, previous: Dictionary, warning: String, gate: String) -> String:
	var context := "首航整备" if previous.is_empty() else "上段本槽：" + preload("res://features/voyage/station_log.gd").describe({key: previous})
	if not warning.is_empty(): context += "\n下段预警：" + warning
	if not gate.is_empty(): return context + "\n不可装配：" + gate
	if candidate.is_empty(): return context + "\n指向或聚焦型号比较，点击或 Enter 装配。"
	var name_: String = candidate.display_name
	if current == candidate: return context + "\n当前已装：" + name_
	var old := ""
	if not current.is_empty(): old = str(current.display_name) + " → "
	var operation := "新增一门：" if current.is_empty() else "替换："
	var stats := PackedStringArray()
	for spec in [["auto_fire_interval", "自动间隔", "秒"], ["range", "射程", "米"], ["hp", "耐久", ""]]:
		var value := str(float(candidate[spec[0]] )).trim_suffix(".0")
		if not current.is_empty(): value = str(float(current[spec[0]])).trim_suffix(".0") + "→" + value
		stats.append(str(spec[1]) + " " + value + str(spec[2]))
	var comparison := context + "\n" + operation + old + name_ + "　·　" + "　".join(stats)
	if float(candidate.get("interference_duration", 0)) > 0.0:
		comparison += "\n" + str(candidate.desc)
	return comparison

## Compare the two actual departure manifests; equipping and reverting is not a change.
static func link_departures(now: Dictionary, previous: Dictionary) -> void:
	for key in now:
		if previous.has(key) and now[key].model != previous[key].model:
			now[key].previous_model = previous[key].model
			now[key].fired = false

static func receipt(rows: Dictionary, main_options: Dictionary, variants: Dictionary) -> String:
	var lines := PackedStringArray()
	for key in rows:
		var row: Dictionary = rows[key]
		if not row.has("previous_model"): continue
		var names := main_options if key == "main" else variants
		var old := str(names.get(row.previous_model, {}).get("display_name", ""))
		var new_name := str(names.get(row.model, {}).get("display_name", ""))
		var change := "卸下" + old
		if not new_name.is_empty():
			change = ("新增" + new_name if old.is_empty() else old + " → " + new_name) + ("，本段有开火" if row.fired else "，本段未记录到开火")
		lines.append(str(row.name) + "：" + change)
	return "\n".join(lines)
