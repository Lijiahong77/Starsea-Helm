extends Node
## Composable presentation/fire boundary. Caller owns battle state and health.
## Integration: add this node; setup(ship); install(sector, index, art, variant).
## Connect loadout_ui.equip_requested to the owning controller; only call
## set_loadout after a successful commit. Update the original scene's loadout,
## health, and visibility as well; this component does not own those values.
## Replace (disable/remove, never duplicate) TrialAutoTurrets with auto_bridge.gd,
## setting its trial and bridge before adding it to the tree. Manual shot: after
## the last aim update, call prepare_legacy_fire(key, muzzle_index, hp, active),
## then immediately call the existing _fire_sub_gun only if it returned true.
## Feed active=false during refit or result states. Host must also gate takeover.
## Muzzle selection is explicit; index 0 is the trial auto caller's default,
## not a claim that the other openings fire together or should never fire.
## Visual-to-gameplay mappings are NOT assumed: pass an explicit variant or "".
const ADAPTER = preload("res://integration_lineup/turret_adapter.gd")
const CONFIG_PATH = "res://integration_progression/turrets.json"
var slots := {}
var variants := {}

func setup(ship: Node) -> bool:
	if not slots.is_empty():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not data is Dictionary or not data.has("variants"):
		return false
	variants = data.variants
	for sector in ["port", "starboard", "dorsal"]:
		for index in range(2):
			var a = ADAPTER.new()
			if not a.bind_slot(ship, sector, index):
				a.free()
				for entry in slots.values():
					entry.adapter.queue_free()
				slots.clear()
				return false
			slots["%s_%d" % [sector, index]] = {"adapter": a, "variant": "", "base_visible": a.original_base.visible}
	return true

func install(sector: String, index: int, model_id: String, variant: String = "") -> bool:
	var key := "%s_%d" % [sector, index]
	# Explicit trial mappings, not approved canon.
	# Pending models are presentation-only and cannot borrow a variant.
	var trial_pairs := {"point_defense": "flak", "rapid": "gatling", "spread": "spread", "area": "area", "heavy": "heavy", "lance": "interference", "anti_air": "anti_air"}
	if not slots.has(key) or not trial_pairs.has(model_id) or trial_pairs[model_id] != variant:
		return false
	var entry: Dictionary = slots[key]
	if not entry.adapter.install(model_id):
		return false
	entry.variant = variant
	entry.adapter.original_base.visible = true
	return true

func uninstall(sector: String, index: int) -> bool:
	var key := "%s_%d" % [sector, index]
	if not slots.has(key):
		return false
	slots[key].adapter.uninstall()
	slots[key].adapter.original_base.visible = slots[key].base_visible
	slots[key].variant = ""
	return true

func config(key: String) -> Dictionary:
	if not slots.has(key):
		return {}
	var id: String = slots[key].variant
	return variants.get(id, {}).duplicate(true)

func sync_visuals() -> void:
	for entry in slots.values():
		entry.adapter.sync_joints()

func prepare_fire(key: String, muzzle_index: int, health: float, active: bool) -> Dictionary:
	# Must be called AFTER final aim update, immediately before creating a shot.
	if not active or health <= 0.0 or config(key).is_empty():
		return {}
	var a = slots[key].adapter
	a.sync_joints()
	return a.muzzle_pose(muzzle_index)

func prepare_legacy_fire(key: String, muzzle_index: int, health: float, active: bool) -> bool:
	if prepare_fire(key, muzzle_index, health, active).is_empty():
		return false
	return slots[key].adapter.sync_legacy_muzzle(muzzle_index)
