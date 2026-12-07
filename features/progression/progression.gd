extends RefCounted
## Isolated historical data adapter. No scenes, spawning, persistence or UI.
## Caller must actually spawn every member of start_wave() and call clear_wave()
## only after all tracked wave enemies are dead. Debug enemies do not count.
## restart_run() models RESULT -> REFIT, retaining cumulative unlocks/loadout.
const WAVE_PATH := "res://features/progression/waves.json"
const TURRET_PATH := "res://features/progression/turrets.json"

var wave_index := 0
var crisis_cleared := 0
var cleared_total := 0
var active := false
var _wave: Dictionary
var _variants: Dictionary
var _slots: Dictionary = {}
var _loadout: Dictionary = {}
var _fresh: Array = []

func _init() -> void:
	var w: Dictionary = _read(WAVE_PATH)
	var t: Dictionary = _read(TURRET_PATH)
	_wave = w.get("wave", {})
	_variants = t.get("variants", {})
	for sid in ["port", "starboard", "dorsal"]:
		_slots[sid] = {"sector": sid, "unlock_at": 0}
		_loadout[sid] = "flak"
	for sid in ["port2", "starboard2", "dorsal2"]:
		var slot: Dictionary = t.get("extra_slots", {}).get(sid, {})
		if not slot.is_empty():
			_slots[sid] = {"sector": slot["sector"], "unlock_at": slot["unlock_at_crisis"]}
			_loadout[sid] = ""

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing progression config: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Invalid progression config: " + path)
		return {}
	return parsed

func compose(index: int) -> Dictionary:
	if index < 1 or _wave.is_empty():
		return {}
	var total := maxi(int(minf(float(_wave["base_count"]) + (index - 1) * float(_wave["count_growth"]), float(_wave["max_count"]))), 1)
	var bomber := 0
	if index >= int(_wave["bomber_start_crisis"]):
		var ratio := minf(float(_wave["bomber_ratio_base"]) + (index - int(_wave["bomber_start_crisis"])) * float(_wave["bomber_ratio_growth"]), float(_wave["bomber_ratio_max"]))
		bomber = clampi(int(roundf(total * ratio)), 0, total)
	return {"interceptor": total - bomber, "bomber": bomber, "total": total, "hp_scale": 1.0 + float(_wave["hp_scale_per_crisis"]) * (index - 1)}

func start_wave() -> Dictionary:
	if active:
		return {}
	var composition := compose(wave_index + 1)
	if composition.is_empty():
		return {}
	wave_index += 1
	active = true
	return composition

func clear_wave() -> bool:
	if not active:
		return false
	active = false
	crisis_cleared += 1
	cleared_total += 1
	for id in _variants:
		var info := variant_info(id)
		if not info.is_empty() and int(info["unlock_at_crisis"]) == _unlock_count():
			_fresh.append({"kind": "variant", "id": id})
	for id in _slots:
		if int(_slots[id]["unlock_at"]) == _unlock_count():
			_fresh.append({"kind": "slot", "id": id})
	return true

func exit_battle() -> bool:
	if not active:
		return false
	active = false
	return true

func restart_run() -> void:
	active = false
	wave_index = 0
	crisis_cleared = 0
	_fresh.clear()

## The playable adapter uses run clears; the historical simulation retains its total.
func _unlock_count() -> int:
	return cleared_total

func is_slot_unlocked(id: String) -> bool:
	return _slots.has(id) and _unlock_count() >= int(_slots[id]["unlock_at"])

func is_variant_unlocked(id: String) -> bool:
	var info := variant_info(id)
	var gate := int(info.get("unlock_at_crisis", -1))
	return gate >= 0 and _unlock_count() >= gate

func variant_info(id: String) -> Dictionary:
	if id not in ["flak", "gatling", "spread", "area", "heavy", "lance", "anti_air"]:
		return {}
	var data: Variant = _variants.get(id, {})
	return data.duplicate(true) if data is Dictionary else {}

func slot_info(id: String) -> Dictionary:
	return _slots.get(id, {}).duplicate(true)

func equip(slot: String, variant: String) -> bool:
	if active or not is_slot_unlocked(slot) or not is_variant_unlocked(variant):
		return false
	_loadout[slot] = variant
	return true

func equipped(slot: String) -> String:
	return str(_loadout.get(slot, ""))

func loadout() -> Dictionary:
	return _loadout.duplicate(true)

func consume_fresh_unlocks() -> Array:
	var result := _fresh.duplicate(true)
	_fresh.clear()
	return result
