extends RefCounted
## Version 1: simultaneous additive groups; optional phase pools after sequence.
const PATH := "res://integration_playable/tactical_waves.json"
const DIRECTIONS := ["front", "port", "starboard", "dorsal"]
const TARGETS := ["auto", "main", "port", "starboard", "dorsal"]
const TARGET_POLICIES := ["initial", "sustained"]
var data: Variant
var error := ""
var run_seed: int
var _rng := RandomNumberGenerator.new()
var _last_id := ""

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	begin_run()

## A new scene or explicit restart starts an independent run; tests can fix a seed.
func begin_run(seed_value: Variant = null) -> void:
	if seed_value == null:
		_rng.randomize()
		run_seed = _rng.seed
	else:
		run_seed = int(seed_value)
		_rng.seed = run_seed
	_last_id = ""

## Only call after every member has spawned successfully.
func commit_selection(selection: Dictionary) -> void:
	if selection.get("legacy", true):
		return
	_last_id = str(selection.id)
	if selection.has("next_rng_state"):
		_rng.state = int(selection.next_rng_state)

func resolve(index: int, factory: Node, override_id := "", context := {}) -> Dictionary:
	error = ""
	if not data is Dictionary or data.get("version") != 1 or not data.get("sequence") is Dictionary or not data.get("recipes") is Dictionary or data.get("fallback") != "legacy":
		error = "战术配置格式或版本无效"
		return {}
	var key := str(index)
	if override_id.is_empty() and data.sequence.has(key) and (not data.sequence[key] is String or str(data.sequence[key]).is_empty()):
		error = "波次配方引用无效: " + key
		return {}
	var id: String = override_id if not override_id.is_empty() else str(data.sequence.get(key, ""))
	var pool_result := {}
	if id.is_empty():
		pool_result = _select_phase(index, factory, context)
		if pool_result.is_empty(): return {}
		id = str(pool_result.get("id", ""))
	if id.is_empty():
		return {"legacy": true}
	if not data.recipes.has(id) or not data.recipes[id] is Dictionary:
		error = "未知战术配方: " + id
		return {}
	var recipe: Dictionary = data.recipes[id]
	if not recipe.get("name") is String or str(recipe.name).is_empty() or not recipe.get("groups") is Array or recipe.groups.is_empty():
		error = "战术名称或组无效: " + id
		return {}
	var total := 0
	for group in recipe.groups:
		if not group is Dictionary or not group.get("kind") is String or not factory.has_enemy_kind(group.kind) or not group.get("direction") in DIRECTIONS or not group.get("target") in TARGETS:
			error = "战术组类型、方位或目标无效: " + id
			return {}
		if not group.get("target_policy", "initial") in TARGET_POLICIES:
			error = "战术组目标策略无效: " + id
			return {}
		var n = group.get("count")
		if not (n is int or n is float) or float(n) != floorf(float(n)) or int(n) < 1 or int(n) > 100:
			error = "战术组数量无效: " + id
			return {}
		total += int(n)
	if total > 100:
		error = "战术组总数过大: " + id
		return {}
	var result := {"legacy": false, "id": id, "recipe": recipe.duplicate(true), "total": total}
	if pool_result.has("next_rng_state"):
		result["next_rng_state"] = pool_result.next_rng_state
	return result

func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high

## Weighted draw from a copy of the committed RNG state.
func _select_phase(index: int, factory: Node, context: Dictionary) -> Dictionary:
	if not data.get("avoid_immediate_repeat", true) is bool:
		error = "战术反重复配置无效"
		return {}
	var phases: Variant = data.get("phases", [])
	if not phases is Array:
		error = "战术阶段格式无效"
		return {}
	var selected: Dictionary = {}
	for phase in phases:
		if not phase is Dictionary or not _whole(phase.get("min_wave"), 8, 1000000) or not _whole(phase.get("max_wave"), int(phase.min_wave), 1000000) or not phase.get("pool") is Array or phase.pool.is_empty():
			error = "战术阶段范围或池无效"
			return {}
		if index >= int(phase.min_wave) and index <= int(phase.max_wave):
			if not selected.is_empty():
				error = "战术阶段范围重叠"
				return {}
			selected = phase
	if selected.is_empty(): return {"id": ""}
	var slots: Array[String] = []
	for entry in selected.pool:
		if not entry is Dictionary or not entry.get("id") is String or str(entry.id).is_empty() or not _whole(entry.get("weight", 1), 1, 20) or not _whole(entry.get("min_wave", selected.min_wave), 8, 1000000) or not _whole(entry.get("max_wave", selected.max_wave), int(entry.get("min_wave", selected.min_wave)), 1000000) or not _whole(entry.get("min_cleared", 0), 0, 1000000):
			error = "战术池条目无效"
			return {}
		var checked := resolve(index, factory, entry.id, context)
		if checked.is_empty(): return {}
		var eligible := index >= int(entry.get("min_wave", selected.min_wave)) and index <= int(entry.get("max_wave", selected.max_wave)) and int(context.get("cleared_total", index - 1)) >= int(entry.get("min_cleared", 0))
		var unlocks: Dictionary = context.get("enemy_first_wave", {})
		for group in checked.recipe.groups:
			if index < int(unlocks.get(group.kind, 1)): eligible = false
		if eligible:
			for n in range(int(entry.get("weight", 1))): slots.append(entry.id)
	if slots.is_empty(): return {"id": ""}
	if data.get("avoid_immediate_repeat", true) and not _last_id.is_empty():
		var alternatives: Array[String] = []
		for slot in slots:
			if slot != _last_id: alternatives.append(slot)
		if not alternatives.is_empty(): slots = alternatives
	var preview := RandomNumberGenerator.new()
	preview.state = _rng.state
	var chosen := preview.randi_range(0, slots.size() - 1)
	return {"id": slots[chosen], "next_rng_state": preview.state}

## Ship local: front -Z, port -X, starboard +X, dorsal +Y.
func spawn_position(direction: String, index: int, count: int, distance: float, ship: Node3D) -> Vector3:
	var spread := (float(index) - float(count - 1) * 0.5) * 7.0
	var p := Vector3.ZERO
	match direction:
		"front": p = Vector3(spread, 12.0, 7.0 - distance)
		"port": p = Vector3(-distance, 12.0, 7.0 + spread)
		"starboard": p = Vector3(distance, 12.0, 7.0 + spread)
		"dorsal": p = Vector3(spread, distance, 7.0 - 12.0)
	return ship.to_global(p)
