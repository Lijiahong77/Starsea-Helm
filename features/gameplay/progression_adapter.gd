extends "res://features/progression/progression.gd"
const TRIAL_PATH := "res://features/gameplay/armored_trial.json"
var armored_trial: Dictionary = _read(TRIAL_PATH)
var support_trial: Dictionary = _read("res://features/gameplay/support_trial.json")

## One permanent fore mount; these options never enter the secondary slot inventory.
var main_variants: Dictionary = _read("res://features/gameplay/main_refit_options.json")
var main_variant: String = "standard"

func is_main_variant_unlocked(id: String) -> bool:
	return main_variants.has(id) and _unlock_count() >= int(main_variants[id].unlock_at)

func equip_main_variant(id: String) -> bool:
	if active or not is_main_variant_unlocked(id):
		return false
	main_variant = id
	return true

func clear_wave() -> bool:
	if not super.clear_wave():
		return false
	for id in main_variants:
		if int(main_variants[id].unlock_at) == crisis_cleared:
			_fresh.append({"kind": "main_variant", "id": id})
	return true

func compose(index: int) -> Dictionary:
	var wave: Dictionary = super.compose(index)
	if wave.is_empty(): return wave
	var count := 0
	if index >= int(armored_trial.first_wave):
		count = clampi(int(armored_trial.count_per_wave), 0, int(wave.interceptor))
	wave.interceptor -= count
	wave["armored"] = count
	for kind in ["jammer", "drone_carrier"]:
		var first := int(support_trial.jammer_first_wave if kind == "jammer" else support_trial.carrier_first_wave)
		var n := mini(int(wave.interceptor), int(support_trial.support_count_per_wave)) if index >= first else 0
		wave.interceptor -= n
		wave[kind] = n
	return wave

func variant_info(id: String) -> Dictionary:
	if id == "anti_armor" or id == "lance":
		return {}
	if id == "interference":
		return _variants.get(id, {}).duplicate(true)
	return super.variant_info(id)

func _unlock_count() -> int:
	return crisis_cleared

func restart_run() -> void:
	super.restart_run()
	main_variant = "standard"
	# Keep legal choices (including a deliberately empty starting mount).
	for slot in _loadout:
		if not is_slot_unlocked(slot):
			_loadout[slot] = ""
		elif not equipped(slot).is_empty() and not is_variant_unlocked(equipped(slot)):
			_loadout[slot] = "flak"

## Empty and presentation-only mounts have no equipped combat variant.
func clear_slot(slot: String) -> bool:
	if active or not is_slot_unlocked(slot):
		return false
	_loadout[slot] = ""
	return true
