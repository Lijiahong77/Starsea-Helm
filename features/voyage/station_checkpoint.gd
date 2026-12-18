extends RefCounted
## The only persistent state is a settled berth, never a live battle. No Object deserialization.
const ENTRY := "res://features/gameplay/playable.tscn"
const USER_SLOT := "user://surface_station_v1.json"
const TEST_ROOT := "res://.godot/station-checkpoint-tests/"
const TEST_ARG := "--station-checkpoint-test="
const RULES := preload("res://features/gameplay/progression_adapter.gd")
const LOG := preload("res://features/voyage/station_log.gd")
const MAX_BYTES := 65536
var path := ""
var message := ""
var from_backup := false

func configure(game: Node) -> void:
	var tree := game.get_tree()
	if game.scene_file_path != ENTRY or tree.current_scene != game or not game._uses_voyage(): return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(TEST_ARG):
			var token := arg.trim_prefix(TEST_ARG)
			if token.is_valid_ascii_identifier(): path = ProjectSettings.globalize_path(TEST_ROOT + token + "/station.json")
			return
	# Probes, scripted main loops, test autoloads and the independent F2 arena cannot use the player slot.
	if DisplayServer.get_name() == "headless" or tree.get_script() != null or tree.root.get_child_count() != 1: return
	if ProjectSettings.get_setting("application/run/main_scene") == ENTRY:
		path = ProjectSettings.globalize_path(USER_SLOT)

func exists() -> bool:
	return not path.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"))

func capture(g) -> Dictionary:
	return {"version":1, "stop":g.progression.crisis_cleared, "total":g.progression.cleared_total,
		"main":g.progression.main_variant, "slots":g.progression.loadout(), "hp":g._turret_health.duplicate(),
		"report":g.last_damage_report.duplicate(true), "reward":g._wave_reward_summary,
		# JSON numbers are doubles; do not lose a bit of PCG state.
		"seed":str(g.tactical.run_seed), "rng":str(g.tactical._rng.state), "last":g.tactical._last_id}

func _number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= 0.0

func _int64_text(v: Variant) -> bool:
	return v is String and v.is_valid_int() and str(v.to_int()) == v

func _valid(d: Dictionary) -> bool:
	if d.get("version") != 1 or not _number(d.get("stop")) or not _number(d.get("total")): return false
	if d.stop < 1 or d.stop != floor(d.stop) or d.total < d.stop or d.total != floor(d.total) or d.total > 2147483647: return false
	if not _int64_text(d.get("rng")) or not _int64_text(d.get("seed")) or not d.get("last") is String: return false
	if not d.get("reward") is String or not d.get("main") is String or not d.get("slots") is Dictionary or not d.get("hp") is Dictionary or not d.get("report") is Dictionary: return false
	var rules := RULES.new()
	rules.crisis_cleared = int(d.stop)
	if not rules.is_main_variant_unlocked(d.main) or d.slots.size() != rules.loadout().size(): return false
	var mounts := {"main":true}
	if not _number(d.hp.get("main")): return false
	for slot: String in rules.loadout():
		var v: Variant = d.slots.get(slot)
		if not v is String: return false
		if not v.is_empty() and (not rules.is_slot_unlocked(slot) or not rules.is_variant_unlocked(v)): return false
		var key := "%s_%d" % [slot.trim_suffix("2"), int(slot.ends_with("2"))]
		mounts[key] = true
		if v.is_empty() == d.hp.has(key): return false
	for key in d.hp:
		if not mounts.has(key) or not _number(d.hp[key]): return false
	if d.report.size() != mounts.size(): return false
	for key in mounts:
		var row: Variant = d.report.get(key)
		if not row is Dictionary or not row.get("name") is String or not row.get("model") is String or not row.get("jammed") is bool: return false
		if not LOG.CONDITIONS.has(row.get("status")) or not _number(row.get("start_hp")) or not _number(row.get("end_hp")): return false
		if row.has("previous_model") and (not row.previous_model is String or not row.get("fired") is bool): return false
	return true

func _read_one(src: String) -> Dictionary:
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES: return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary: return {}
	var payload: Variant = json.data.get("payload")
	if not payload is String or payload.sha256_text() != json.data.get("sha256"): return {}
	if json.parse(payload) != OK or not json.data is Dictionary or not _valid(json.data): return {}
	return json.data

func read_station() -> Dictionary:
	from_backup = false
	if not exists(): return {}
	var d := _read_one(path)
	if d.is_empty():
		d = _read_one(path + ".bak")
		from_backup = not d.is_empty()
	message = "存档损坏或不兼容；原文件已保留。" if d.is_empty() else ("已从备份恢复。" if from_backup else "已继续停泊记录。")
	return d

func save_station(d: Dictionary) -> bool:
	message = "保存失败；未退出。请检查存储后按 F8 重试。"
	if path.is_empty() or not _valid(d): return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK: return false
	var prior := _read_one(path)
	if exists() and prior.is_empty() and _read_one(path + ".bak").is_empty():
		message = "未保存：旧档无法校验，已保留原文件；未退出。"
		return false
	var body := JSON.stringify(d, "", false, true)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	var ok := f.store_string(JSON.stringify({"payload":body, "sha256":body.sha256_text()}))
	f.flush()
	ok = ok and f.get_error() == OK
	f.close()
	if not ok or _read_one(tmp).is_empty(): return false
	# Always retain a known-good generation across replacement (including failed promotion).
	if not prior.is_empty():
		var bak := path + ".bak"
		if DirAccess.copy_absolute(path, bak + ".tmp") != OK or _read_one(bak + ".tmp").is_empty(): return false
		if DirAccess.rename_absolute(bak + ".tmp", bak) != OK: return false
	if DirAccess.rename_absolute(tmp, path) != OK or _read_one(path).is_empty(): return false
	message = "本次停泊已保存。"
	return true
