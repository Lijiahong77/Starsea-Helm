extends "res://integration_progression/progression.gd"
const TRIAL_PATH := "res://integration_playable/armored_trial.json"
var armored_trial: Dictionary = _read(TRIAL_PATH)
var support_trial: Dictionary = _read("res://integration_playable/support_trial.json")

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

func clear_wave() -> bool:
	if not super.clear_wave(): return false
	if cleared_total == int(variant_info("interference").unlock_at_crisis):
		_fresh.append({"kind": "variant", "id": "interference"})
	return true
## Empty and presentation-only mounts have no equipped combat variant.
func clear_slot(slot: String) -> bool:
	if active or not is_slot_unlocked(slot):
		return false
	_loadout[slot] = ""
	return true
