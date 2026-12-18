extends "res://scripts/whitebox/whitebox_view.gd"
## Isolated wave/enemy integration. Loadout and turret systems remain the base trial.
signal playable_wave_started(index: int, composition: Dictionary)
signal playable_wave_cleared(index: int)
const FACTORY = preload("res://features/gameplay/factory.gd")
const PROGRESSION = preload("res://features/gameplay/progression_adapter.gd")
const LOADOUT_BRIDGE = preload("res://features/loadout/loadout_bridge.gd")
const LOADOUT_UI = preload("res://features/loadout/loadout_ui.gd")
const AUTO_BRIDGE = preload("res://features/gameplay/auto_lead.gd")
var loadout_bridge: Node
const WRECK_VISUALS := preload("res://features/gameplay/wreck_visuals.gd")
var _wreck_visuals: WRECK_VISUALS

func _sync_wreck_visuals() -> void:
	if _wreck_visuals: _wreck_visuals.sync(_turret_health, loadout_bridge.slots)

func _sync_visual_slots() -> void:
	super._sync_visual_slots()
	_sync_wreck_visuals()

## Trial-only per-physical-mount manual timers; switching control never clears them.
var _manual_cooldowns := {}
var _main_manual_interval := 0.0
@onready var _alternate_main = preload("res://features/gameplay/alternate_main.gd").new()
@onready var _cooldown_bar: ProgressBar = $Overlay/WeaponCooldown

## Provisional takeover framing by installed model; x = camera-local height, y = back distance.
## The offset follows aim pitch to retain the turret silhouette; inspect hull clearance.
@export_group("Takeover Camera Framing")
@export_range(0.0, 8.0, 0.1) var camera_point_defense_height := 1.6
@export_range(0.0, 8.0, 0.1) var camera_point_defense_back := 3.0
@export_range(0.0, 8.0, 0.1) var camera_rapid_height := 1.7
@export_range(0.0, 8.0, 0.1) var camera_rapid_back := 3.0
@export var camera_heavy := Vector2(1.7, 3.0)
@export var camera_spread := Vector2(1.7, 3.0)
@export var camera_anti_air := Vector2(1.7, 3.0)
@export var camera_anti_armor := Vector2(1.7, 3.0)
@export var camera_area := Vector2(1.7, 3.0)
@export var camera_lance := Vector2(1.7, 3.0)
## View pitch is independent of the gun; reticle marks its trajectory at this distance.
@export_range(0.0, 35.0, 1.0) var takeover_look_down_degrees := 5.0
@export_range(10.0, 500.0, 1.0) var takeover_reticle_distance := 100.0
@export_group("")

## Adjustable runtime placement; original imported ship and its nodes remain unchanged on disk.
@export_group("Bridge Monitor Placement")
@export_range(0.0, 1.0, 0.01) var monitor_raise := 0.20
@export_range(1.0, 1.3, 0.01) var monitor_size := 1.02
@export_range(-15.0, 15.0, 1.0) var monitor_tilt_degrees := -5.0
@export_range(0.0, 0.3, 0.005) var monitor_outer_spacing := 0.15
@export_range(0.0, 0.3, 0.005) var monitor_inner_spacing := 0.045
@export_range(0.0, 0.5, 0.01) var bridge_camera_raise := 0.10
@export_group("")

func _place_bridge_monitors() -> void:
	for entry in [["Monitor_Port_Case", -monitor_outer_spacing], ["Monitor_Fore_Case", -monitor_inner_spacing], ["Monitor_Dorsal_Case", monitor_inner_spacing], ["Monitor_Starboard_Case", monitor_outer_spacing]]:
		var monitor := $Ship.find_child(entry[0], true, false) as Node3D
		if monitor == null:
			push_error("Missing monitor case: " + str(entry[0]))
			continue
		monitor.position += Vector3(entry[1], monitor_raise, 0.0)
		monitor.scale *= monitor_size
		monitor.rotate_object_local(Vector3.RIGHT, deg_to_rad(monitor_tilt_degrees))

func _set_view(index: int) -> void:
	super._set_view(index)
	if index == 0:
		camera.global_position.y += bridge_camera_raise
	if is_instance_valid(_sector_readout): _update_battle_status()

func _apply_rotation() -> void:
	super._apply_rotation()
	if _sub_follow_active:
		camera.rotation.x -= deg_to_rad(takeover_look_down_degrees)

func _update_takeover_reticle() -> void:
	var crosshair: Control = $Overlay/Crosshair
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var point := screen_center
	if _sub_follow_active and is_instance_valid(loadout_bridge):
		var key := "%s_%d" % [_sector, _slot]
		if loadout_bridge.slots.has(key):
			var adapter = loadout_bridge.slots[key].adapter
			adapter.sync_joints()
			var pose: Dictionary = adapter.muzzle_pose(0)
			var target: Vector3 = pose.position + pose.direction * takeover_reticle_distance
			if not camera.is_position_behind(target):
				point = camera.unproject_position(target)
	crosshair.position = point - crosshair.size * 0.5
	# Both indicators use the projected shot direction, not a fixed screen anchor.
	_cooldown_bar.position = point + Vector2(-_cooldown_bar.size.x * 0.5, 13.0)

func _aim_sub_gun() -> void:
	super._aim_sub_gun()
	if not _sub_follow_active or not is_instance_valid(loadout_bridge):
		return
	var key := "%s_%d" % [_sector, _slot]
	if not loadout_bridge.slots.has(key):
		return
	var adapter = loadout_bridge.slots[key].adapter
	var profiles := {
		"point_defense": Vector2(camera_point_defense_height, camera_point_defense_back),
		"rapid": Vector2(camera_rapid_height, camera_rapid_back),
		"heavy": camera_heavy, "spread": camera_spread, "anti_air": camera_anti_air,
		"anti_armor": camera_anti_armor, "area": camera_area, "lance": camera_lance,
	}
	var framing: Vector2 = profiles.get(adapter.model_id, Vector2(sub_camera_height, sub_camera_back_distance))
	var pitch_node := _sub_joint("Pitch")
	if pitch_node != null:
		var aim_basis := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
		camera.global_position = pitch_node.global_position + aim_basis * Vector3(0.0, framing.x, framing.y)

func _build_refit() -> void:
	_refit = LOADOUT_UI.new()
	if _uses_voyage(): _refit.preview_text = _preview_secondary
	_refit.gate_reason = _refit_gate
	_refit.main_options = progression.main_variants
	_refit.current_main = progression.main_variant
	_refit.main_equip_requested.connect(equip_main_variant)
	_refit.name = "LoadoutUI"
	$Overlay.add_child(_refit)
	_refit.closed.connect(_close_refit)
	_refit.equip_requested.connect(_equip_model)

const REFIT_VARIANTS := {"point_defense": "flak", "rapid": "gatling", "spread": "spread", "area": "area", "heavy": "heavy", "interference": "interference", "anti_air": "anti_air"}
const REFIT_NOTES := preload("res://features/voyage/refit_notes.gd")

func _preview_secondary(sector: String, index: int, id: String) -> String:
	if not is_instance_valid(loadout_bridge): return ""
	var key := "%s_%d" % [sector, index]
	var warning: String = voyage_panel.warning.text if voyage_phase == "docked" else ""
	return REFIT_NOTES.preview(key, loadout_bridge.config(key), loadout_bridge.variants.get(REFIT_VARIANTS.get(id, ""), {}), last_damage_report.get(key, {}), warning, _refit_gate(sector, index, id))

func _refit_gate(sector: String, index: int, model_id: String) -> String:
	if sector == "main" and index == 0:
		if not progression.main_variants.has(model_id): return "无此主炮型号"
		return "" if progression.is_main_variant_unlocked(model_id) else "本局清完第 %d 波" % int(progression.main_variants[model_id].unlock_at)
	if index not in [0, 1] or not loadout.has(sector): return "无此炮位"
	var slot := sector + ("2" if index == 1 else "")
	if not progression.is_slot_unlocked(slot):
		return "本局清完第 %d 波" % int(progression.slot_info(slot).unlock_at)
	if model_id.is_empty(): return ""
	var variant: String = REFIT_VARIANTS.get(model_id, "")
	if progression.is_variant_unlocked(variant): return ""
	var gate := int(progression.variant_info(variant).get("unlock_at_crisis", -1))
	return "本轮未开放" if gate < 0 else "本局清完第 %d 波" % gate

## Public refit entry: validates the live phase as well as the run's unlocks.
func equip_main_variant(id: String) -> bool:
	if _battle_state != "preparing" or _voyage_timer >= 0.0 or not progression.equip_main_variant(id):
		return false
	_refit.current_main = progression.main_variant
	_refit.set_loadout(loadout)
	_save_berth()
	_update_instructions()
	return true

func _equip_model(sector: String, index: int, model_id: String) -> void:
	if _battle_state != "preparing" or _voyage_timer >= 0.0 or not is_instance_valid(loadout_bridge):
		return
	var reason := _refit_gate(sector, index, model_id)
	if not reason.is_empty():
		_refit.selection.text = reason
		return
	var variant: String = REFIT_VARIANTS.get(model_id, "")
	var progression_slot := sector + ("2" if index == 1 else "")
	var art_id := "lance" if model_id == "interference" else model_id
	var ok: bool = loadout_bridge.uninstall(sector, index) if model_id.is_empty() else loadout_bridge.install(sector, index, art_id, variant)
	if not ok:
		return
	if variant.is_empty():
		progression.clear_slot(progression_slot)
	else:
		progression.equip(progression_slot, variant)
	_on_refit_changed(sector, index, model_id)
	if variant.is_empty():
		_turret_health.erase("%s_%d" % [sector, index])
		_update_battle_status()
	_refit.set_loadout(loadout)
	_save_berth()

var progression = PROGRESSION.new()
var _standard_growth: Dictionary = progression._read("res://features/gameplay/standard_gun_growth.json")
var enemy_factory: Node3D
var _alive := {}
var _generation := 0
var _jammed := {}
var _jam_cues := {}
var tactical = preload("res://features/gameplay/tactical_waves.gd").new()
var _tactical_override := ""
var _tactical_hint := ""
## Keep the latest award readable throughout preparation, even after closing the refit UI.
var _wave_reward_summary := ""

const LOGBOOK := preload("res://features/voyage/station_log.gd")
const STATION_PANEL := preload("res://features/voyage/station_panel.gd")
var dock_console
const STATION_CUES := preload("res://features/voyage/station_cues.gd")
const CONTACT_WATCH := preload("res://features/voyage/contact_watch.gd")
enum NoticeRank { ROUTINE, SHIELD_BREAK, JAM, LOST }
var _notice_rank := NoticeRank.ROUTINE
var _contacts := ""
var _local_contacts := {}
var _sector_readout: PanelContainer
var _contact_timer := 0.0
const BASE_KINDS := ["interceptor", "bomber", "armored", "jammer", "drone_carrier"]
@export_group("Voyage")
@export_range(0.25, 8.0, 0.05) var disengage_seconds := 4.2
@export_range(0.25, 8.0, 0.05) var approach_seconds := 5.4
@export_group("")
var checkpoint := preload("res://features/voyage/station_checkpoint.gd").new()
var _opening_checkpoint_hint := ""
var voyage_phase := "cruise"
var voyage_panel: PanelContainer
var station_cues: Node3D
const BRIDGE_AUDIO := preload("res://features/voyage/bridge_audio.gd")
var bridge_audio: BRIDGE_AUDIO
var _voyage_timer := -1.0 # Opening cruise is a departure briefing; timed cruise is post-clear.
var _space_held := false
var _starting_mounts := {}
var last_damage_report := {}
var _disabled_order := PackedStringArray() # Installed guns disabled in this encounter, in hit order.

func _uses_voyage() -> bool:
	return true

func _setup_voyage() -> void:
	if not _uses_voyage(): return
	bridge_audio = BRIDGE_AUDIO.new()
	$Overlay.add_child(bridge_audio)
	$TrialProjectiles.child_entered_tree.connect(_audible_shot)
	voyage_panel = STATION_PANEL.new()
	voyage_panel.name = "StationLog"
	$Overlay.add_child(voyage_panel)
	_sector_readout = preload("res://features/voyage/sector_readout.gd").new()
	_sector_readout.name = "SectorReadout"; $Overlay.add_child(_sector_readout)
	station_cues = STATION_CUES.new()
	station_cues.name = "station_cues"
	station_cues.approach_seconds = approach_seconds
	add_child(station_cues)
	dock_console = preload("res://features/voyage/dock_console.gd").new()
	dock_console.name = "DockConsole"
	$Overlay.add_child(dock_console)
	dock_console.setup(self)
	var pause_help := preload("res://features/voyage/pause_help.gd").new()
	pause_help.name = "PauseHelp"
	pause_help.audio = bridge_audio
	# Keep the selected seat and camera; sustained fire requires a new click on resume.
	pause_help.opened.connect(_alternate_main.release_trigger)
	pause_help.space_changed.connect(func(down: bool): _space_held = down)
	add_child(pause_help)
	_set_voyage_phase("cruise")

func _set_voyage_phase(next: String, duration := -1.0) -> void:
	if not _uses_voyage(): return
	if bridge_audio: bridge_audio.clear()
	_notice_rank = NoticeRank.ROUTINE
	_contacts = ""
	_local_contacts.clear()
	_contact_timer = 0.0
	voyage_phase = next
	_update_battle_status()
	_voyage_timer = duration
	if station_cues:
		station_cues.service_required = false
		for row: Dictionary in last_damage_report.values():
			if row.get("status", "") in ["lost", "damaged"]:
				station_cues.service_required = true
				break
		station_cues.set_phase(next, progression.crisis_cleared)
	if next == "docked":
		voyage_panel.present(progression.crisis_cleared, LOGBOOK.technician_line(last_damage_report), LOGBOOK.describe(last_damage_report), _wave_reward_summary, LOGBOOK.forecast(preview_next_wave()))
		voyage_panel.show_refit_note(REFIT_NOTES.receipt(last_damage_report, progression.main_variants, loadout_bridge.variants))
		_set_ui_mode(true)
		dock_console.enter()
	elif voyage_panel: voyage_panel.hide()
	if next != "docked" and dock_console and dock_console.visible:
		dock_console.leave()
		_sector = ""
		_set_view(0)
		_set_ui_mode(false)
	_sync_voyage_hud()
	_update_instructions()

func _sync_voyage_hud() -> void:
	if not voyage_panel: return
	var fitting := _refit.visible
	# The old receipt remains the formatter/backing data, never a second dock HUD.
	voyage_panel.visible = false
	instructions.visible = not fitting and voyage_phase not in ["docked", "defeat"]
	_battle_status.visible = not fitting and _voyage_timer < 0.0 and voyage_phase not in ["docked", "defeat"] and not _show_sector_readout()
	_sector_readout.visible = _show_sector_readout()
	_hit_notice.visible = not fitting and _voyage_timer < 0.0 and voyage_phase != "docked"

func _advance_transit() -> void:
	if _voyage_timer < 0.0: return
	if voyage_phase == "cruise": _set_voyage_phase("approach", approach_seconds)
	elif voyage_phase == "approach":
		# Service the arriving loadout. Keep the previous leg's actual damage
		# record immutable; reloading a checkpoint does not replay this repair.
		for key in last_damage_report:
			var row: Dictionary = last_damage_report[key]
			if row.status in ["lost", "damaged"]: _turret_health[key] = row.start_hp
		_sync_wreck_visuals()
		_set_voyage_phase("docked")
		_save_berth()

func _open_refit() -> void:
	if _voyage_timer >= 0.0: return
	if _wave_active() and _notice_time > 0 and _notice_rank >= NoticeRank.JAM: return
	super._open_refit()
	_sync_voyage_hud()

func _close_refit() -> void:
	super._close_refit()
	_sync_voyage_hud()

## Explicit controlled-preview hook; ordinary play uses the configured sequence.
func set_tactical_trial_override(id: String) -> void:
	_tactical_override = id

func _ready() -> void:
	if not Engine.is_editor_hint():
		# F2 inherits this scene but deliberately uses the original cabin and feeds.
		if not _uses_voyage() and has_node("BridgeInterior"):
			$BridgeInterior.free()
			if has_node("Ship/PlayerExterior"): $Ship/PlayerExterior.free()
			for n in $Ship.find_children("*", "", true, false):
				if n.has_meta("legacy_cabin"): n.layers = 1
			for n in get_tree().get_nodes_in_group("authored_turret"):
				if is_ancestor_of(n): n.free()
			$PlayerCamera.set_cull_mask_value(18, true)
		_place_bridge_monitors()
	loadout = {"port": ["point_defense", ""], "starboard": ["point_defense", ""], "dorsal": ["point_defense", ""]}
	super._ready()
	if Engine.is_editor_hint():
		return
	if not preload("res://features/gameplay/bow_main_v01.gd").install(main_yaw, main_pitch, main_muzzle):
		push_error("Bow v01 art binding failed; keeping whitebox main gun")
	loadout_bridge = LOADOUT_BRIDGE.new()
	_main_manual_interval = float(progression._read(progression.TURRET_PATH).get("main_gun", {}).get("manual_fire_interval", 0.0))
	playable_wave_cleared.connect(_rescale_main_reload)
	loadout_bridge.name = "LoadoutBridge"
	add_child(loadout_bridge)
	if not loadout_bridge.setup($Ship):
		push_error("Loadout slot binding failed")

	for sector in ["port", "starboard", "dorsal"]:
		if not loadout_bridge.install(sector, 0, "point_defense", "flak"):
			push_error("Initial turret model failed: " + sector)
	# The F2 arena deliberately zeros healthy mounts to isolate its chosen weapon.
	if _uses_voyage():
		_wreck_visuals = WRECK_VISUALS.new()
		_wreck_visuals.bind_bow(main_yaw.get_parent())
	var old_auto := get_node("TrialAutoTurrets")
	remove_child(old_auto)
	old_auto.queue_free()
	var new_auto = AUTO_BRIDGE.new()
	_alternate_main.trial = self
	_alternate_main.config = progression._read("res://features/gameplay/alternate_main_trial.json")
	add_child(_alternate_main)
	new_auto.name = "TrialAutoTurrets"
	new_auto.trial = self
	new_auto.bridge = loadout_bridge
	add_child(new_auto)
	# Base sample enemies use the old attack handler: remove them, never connect both.
	_remove_enemies()
	_destroyed_count = 0
	_enemy_total = 0
	enemy_factory = FACTORY.new()
	enemy_factory.counter_fire = new_auto
	enemy_factory.target_provider = _find_trial_target
	enemy_factory.jammer_target_provider = _find_jammer_target
	enemy_factory.battle_enabled = _wave_active
	enemy_factory.projectile_damage = trial_enemy_damage
	enemy_factory.turret_hit.connect(_apply_enemy_damage)
	enemy_factory.drone_spawned.connect(_register_drone)
	enemy_factory.jammer_hit.connect(_apply_jam)
	add_child(enemy_factory)
	_setup_voyage()
	if _uses_voyage(): _init_checkpoint.call_deferred()
	_battle_state = "preparing"
	_combat_started = false
	_update_instructions()

func _init_checkpoint() -> void:
	checkpoint.configure(self)
	if checkpoint.exists():
		_opening_checkpoint_hint = "F9  继续上次停泊　·　空格另开航程（下次停泊替换旧档）"
	_update_instructions()

func _opening_berth() -> bool:
	return _uses_voyage() and voyage_phase == "cruise" and _voyage_timer < 0.0 and _battle_state == "preparing" and progression.wave_index == 0

func _save_berth() -> bool:
	if checkpoint.path.is_empty() or voyage_phase != "docked" or _battle_state != "preparing": return false
	var ok := checkpoint.save_station(checkpoint.capture(self))
	voyage_panel.checkpoint_feedback(checkpoint.message, ok)
	if dock_console and dock_console.visible: dock_console.save_info(checkpoint.message,ok)
	if not ok and _refit.visible: _refit.selection.text = checkpoint.message
	return ok

func _checkpoint_key(event: InputEvent) -> bool:
	if checkpoint.path.is_empty() or not event is InputEventKey or event.echo or not event.pressed: return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed or _refit.visible: return false
	if event.keycode == KEY_F8 and voyage_phase == "docked":
		if _save_berth(): get_tree().quit()
		return true
	if event.keycode == KEY_F9 and _opening_berth() and checkpoint.exists():
		var d := checkpoint.read_station()
		if not d.is_empty() and _restore_berth(d):
			voyage_panel.checkpoint_feedback(checkpoint.message, true)
			dock_console.save_info(checkpoint.message,true)
		else:
			_opening_checkpoint_hint = checkpoint.message if d.is_empty() else "装配资源不可用；未读取存档。"
			_update_instructions()
		return true
	return false

func _install_checkpoint_fit(side: String, index: int, model: String) -> bool:
	if model.is_empty(): return loadout_bridge.uninstall(side, index)
	return loadout_bridge.install(side, index, "lance" if model == "interference" else model, REFIT_VARIANTS[model])

func _restore_berth(d: Dictionary) -> bool:
	# Validate the complete document first; apply visual mounts before committing progression.
	var fits := loadout.duplicate(true)
	var changed := []
	for side: String in fits:
		for i in 2:
			var v: String = d.slots[side + ("2" if i == 1 else "")]
			var model := "" if v.is_empty() else str(REFIT_VARIANTS.find_key(v))
			if model != loadout[side][i]:
				if not _install_checkpoint_fit(side, i, model):
					for item in changed: _install_checkpoint_fit(item[0], item[1], item[2])
					return false
				changed.append([side, i, loadout[side][i]])
			fits[side][i] = model
	progression.wave_index = int(d.stop)
	progression.crisis_cleared = int(d.stop)
	progression.cleared_total = int(d.total)
	progression._loadout = d.slots.duplicate()
	progression.main_variant = d.main
	progression._fresh.clear() # Receipt is history, not a new clear/unlock event.
	loadout = fits
	_refit.current_main = d.main
	_refit.set_loadout(loadout)
	_turret_health = d.hp.duplicate()
	_sync_visual_slots()
	_wave_index = int(d.stop) + 1
	last_damage_report = d.report.duplicate(true)
	_wave_reward_summary = d.reward
	tactical.begin_run(d.seed.to_int())
	tactical._rng.state = d.rng.to_int()
	tactical._last_id = d.last
	_sector = ""
	_set_view(0)
	_set_ui_mode(false)
	_set_voyage_phase("docked") # No clear, RNG commit, reward signal or automatic re-save.
	return true

func _manual_ready(key: String) -> bool:
	return float(_manual_cooldowns.get(key, 0.0)) <= 0.0

func _standard_upgrade_label(clears: int) -> String:
	var labels := PackedStringArray()
	for rule in _standard_growth.values():
		if clears == int(rule.after_clears):
			labels.append(str(rule.label))
	return "、".join(labels)

func _standard_multiplier(stat: String, clears: int) -> float:
	# Each tier is relative to the base gun. Choose the latest earned tier,
	# not the last JSON entry, and never multiply two reload tiers together.
	var latest := -1
	var multiplier := 1.0
	for rule in _standard_growth.values():
		var threshold := int(rule.after_clears)
		if rule.stat == stat and threshold <= clears and threshold > latest:
			latest = threshold
			multiplier = float(rule.multiplier)
	return multiplier

func _standard_gun_interval(manual: bool) -> float:
	return (_main_manual_interval if manual else trial_auto_interval) * _standard_multiplier("reload", progression.crisis_cleared)

func _standard_auto_interval() -> float:
	return _main_interval(false)

func _main_interval(manual: bool) -> float:
	return _standard_gun_interval(manual) if _alternate_main.variant() == "standard" else _alternate_main.interval(manual)

func _standard_speed_multiplier() -> float:
	return _standard_multiplier("shot_speed", progression.crisis_cleared)

func _rescale_main_reload(_wave_index_cleared: int) -> void:
	if _alternate_main.variant() != "standard": return
	# A clear can land while a manual round is reloading; preserve the fraction already loaded.
	var clears: int = progression.crisis_cleared
	if _manual_cooldowns.has("main"):
		_manual_cooldowns.main *= _standard_multiplier("reload", clears) / _standard_multiplier("reload", clears - 1)

func _fire_main_gun() -> Node3D:
	match _alternate_main.variant():
		"starburst":
			var shell: Node3D = _alternate_main.launch_star("")
			if shell != null: _note_fired("main")
			return shell
		"beam":
			if _alternate_main.operational() and _alternate_main.manual_seat() and not _ui_mode:
				_alternate_main.held = true
				return _alternate_main.begin_beam()
			return null
	if _battle_state != "active" or float(_turret_health.get("main", 0.0)) <= 0.0 or not _manual_ready("main"):
		return null
	var shot := super._fire_main_gun()
	if shot != null:
		_manual_cooldowns["main"] = _standard_gun_interval(true)
		_note_fired("main")
	return shot

func _fire_sub_gun() -> Node3D:
	var key := "%s_%d" % [_sector, _slot]
	if not is_instance_valid(loadout_bridge):
		return null
	var pose: Dictionary = loadout_bridge.prepare_fire(key, 0, float(_turret_health.get(key, 0.0)), _battle_state == "active")
	if pose.is_empty() or not _manual_ready(key):
		return null
	var cfg: Dictionary = loadout_bridge.config(key)
	var target: Node3D = _manual_missile_target(pose, cfg) if cfg.get("homing", false) else null
	var shot := _spawn_variant_shots(pose, cfg, "", target)
	if shot != null:
		_manual_cooldowns[key] = maxf(0.0, float(cfg.get("manual_fire_interval", 0.0)))
		_note_fired(key)
	return shot

## Shared by player and automatic fire. Missing fan fields retain single-shot behavior.
func _manual_missile_target(pose: Dictionary, cfg: Dictionary) -> Node3D:
	_update_takeover_reticle()
	var crosshair: Control = $Overlay/Crosshair
	var reticle := crosshair.position + crosshair.size * 0.5
	var viewport_rect := get_viewport().get_visible_rect()
	var best := float(cfg.get("manual_lock_radius_pixels", 90.0))
	var selected: Node3D = null
	for enemy in get_tree().get_nodes_in_group("trial_enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0 or camera.is_position_behind(enemy.global_position):
			continue
		if pose.position.distance_to(enemy.global_position) > float(cfg.range):
			continue
		var point := camera.unproject_position(enemy.global_position)
		if not viewport_rect.has_point(point):
			continue
		var distance := point.distance_to(reticle)
		if distance < best:
			best = distance
			selected = enemy
	return selected

func _spawn_variant_shots(pose: Dictionary, cfg: Dictionary, source: String, target: Node3D = null) -> Node3D:
	var count := maxi(1, int(cfg.get("pellet_count", 1)))
	var fan := deg_to_rad(float(cfg.get("fan_degrees", 0.0)))
	var direction: Vector3 = pose.direction.normalized()
	var axis := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var first: Node3D = null
	for i in range(count):
		var angle := 0.0 if count == 1 else fan * (float(i) / float(count - 1) - 0.5)
		var shot = TRIAL_PROJECTILE.new()
		shot.visual_kind = "interference" if cfg.get("interference_duration", 0.0) > 0.0 else str(pose.get("model_id", "point_defense"))
		shot.direction = direction.rotated(axis, angle).normalized()
		shot.speed = float(cfg.projectile_speed)
		shot.damage = float(cfg.projectile_damage)
		shot.explosion_radius = float(cfg.get("explosion_radius", 0.0))
		shot.armor_multiplier = float(cfg.get("armor_multiplier", -1.0))
		shot.interference_duration = float(cfg.get("interference_duration", 0.0))
		shot.interference_movement_multiplier = float(cfg.get("interference_movement_multiplier", 1.0))
		shot.interference_attack_multiplier = float(cfg.get("interference_attack_multiplier", 1.0))
		shot.lifetime = float(cfg.projectile_max_lifetime)
		shot.auto_source = source
		if cfg.get("homing", false):
			shot.homing_target = target
			shot.homing_turn_degrees_per_second = float(cfg.get("homing_turn_degrees_per_second", 0.0))
		$TrialProjectiles.add_child(shot)
		shot.global_position = pose.position
		if first == null:
			first = shot
	return first

func _process(delta: float) -> void:
	super._process(delta)
	if _notice_time <= 0.0: _notice_rank = NoticeRank.ROUTINE
	if _uses_voyage() and voyage_phase == "battle":
		_contact_timer -= delta
		if _contact_timer <= 0.0:
			_contact_timer = 0.4
			var report := CONTACT_WATCH.scan($Ship, $Interceptors, _alive, not _tactical_hint.is_empty())
			if report.overview != _contacts or report.sides != _local_contacts:
				_contacts = report.overview
				_local_contacts = report.sides
				_update_battle_status()
	if _voyage_timer >= 0.0:
		_voyage_timer = maxf(0.0, _voyage_timer - delta)
		station_cues.transit_sample(clampf(1.0-_voyage_timer/(disengage_seconds if voyage_phase=="cruise" else approach_seconds),0.0,1.0))
		if _voyage_timer == 0.0: _advance_transit()
	for key in _manual_cooldowns:
		_manual_cooldowns[key] = maxf(0.0, float(_manual_cooldowns[key]) - delta)
		if key == "main" and is_zero_approx(_manual_cooldowns[key]):
			_manual_cooldowns[key] = 0.0
	for key in _jammed.keys():
		_jammed[key] = maxf(0.0, float(_jammed[key]) - delta)
		if float(_jammed[key]) <= 0.0:
			_jammed.erase(key)
			if is_instance_valid(_jam_cues.get(key)): _jam_cues[key].queue_free()
			_jam_cues.erase(key)
			_update_battle_status()
	if is_instance_valid(loadout_bridge):
		loadout_bridge.sync_visuals()
	_update_takeover_reticle()
	_update_weapon_cooldown()

func _update_weapon_cooldown() -> void:
	if _battle_state != "active" or _view_index == 7 or _refit.visible:
		_cooldown_bar.hide()
		return
	var main := _view_index == 0
	var key := "main" if main else "%s_%d" % [_sector, _slot]
	var cfg: Dictionary = {} if main else loadout_bridge.config(key)
	if (not main and cfg.is_empty()) or float(_turret_health.get(key, 0.0)) <= 0.0 or (not _main_control and not trial_auto_enabled):
		_cooldown_bar.hide()
		return
	var interval: float
	var remaining: float
	if _main_control:
		interval = _main_interval(true) if main else float(cfg.manual_fire_interval)
		remaining = float(_manual_cooldowns.get(key, 0.0))
	else:
		interval = _main_interval(false) if main else float(cfg.auto_fire_interval)
		remaining = $TrialAutoTurrets.cooldown_remaining(key, interval)
	if main and _alternate_main.has_beam():
		_cooldown_bar.value = _alternate_main.channel_left / float(_alternate_main.config.beam.max_channel_seconds)
		_cooldown_bar.show()
		return
	_cooldown_bar.value = 1.0 - remaining / interval if interval > 0.0 else 1.0
	_cooldown_bar.visible = _main_control or remaining > 0.0

func _update_instructions() -> void:
	super._update_instructions()
	if instructions != null:
		if _voyage_timer >= 0.0:
			var stop: int = progression.crisis_cleared
			var transit := "航段 %02d  /  脱离战区，驶向地表" % stop if voyage_phase == "cruise" else STATION_PANEL.station_name(stop) + "  /  地表进近 · 正在下降"
			instructions.text = transit + "\n空格  跳过此段　·　也可等待自动靠站"
			return
		if _uses_voyage() and voyage_phase in ["cruise", "battle"]:
			instructions.text = _bridge_prompt()
		for id in LOADOUT_UI.IDS:
			instructions.text = instructions.text.replace(id, LOADOUT_UI.display_name(id))
		if _view_index == 0:
			instructions.text = instructions.text.replace("视角：舰桥", "视角：舰桥 · %s" % progression.main_variants[progression.main_variant].display_name)
			if _main_control and progression.main_variant == "beam":
				instructions.text = instructions.text.replace("左键发射", "按住左键照射，松开即停；能量耗尽后冷却")
		if _battle_state == "active" and not _tactical_hint.is_empty() and (_view_index == 0 or not _uses_voyage()):
			instructions.text += "\n" + _tactical_hint
		elif _battle_state == "preparing" and not _wave_reward_summary.is_empty():
			instructions.text += "\n" + _wave_reward_summary
		if _opening_berth() and not _opening_checkpoint_hint.is_empty(): instructions.text += "\n" + _opening_checkpoint_hint
		if _can_open_test_bench(): instructions.text += "\nF2 舰桥测试台（独立试验）"

func _can_open_test_bench() -> bool:
	return OS.is_debug_build() and _battle_state == "preparing" and progression.wave_index == 0 and get_tree().current_scene == self and not (is_instance_valid(_refit) and _refit.visible)

## Teach the action available in the current seat, rather than listing every binding at launch.
func _bridge_prompt() -> String:
	if _ui_mode:
		return "舰桥光标　·　点击监控屏选视角，中键返回鼠标观察。" if _view_index == 0 else "中键收起光标，返回观察。"
	var opening: bool = voyage_phase == "cruise" and progression.wave_index == 0
	if opening and _view_index == 0 and not _main_control:
		return "货运航程  /  舰长出发单\n下一座%s　·　空格出发　·　B 查看装配　·　P 暂停与操作帮助" % STATION_PANEL.station_name(1)
	var hint: String
	if _view_index == 7:
		hint = "舰尾监控　·　这里只能观察。按 1 回舰桥。"
	else:
		var key := "main" if _view_index == 0 else "%s_%d" % [_sector, _slot]
		var seat := "主炮" if _view_index == 0 else "%s %d 号" % [SECTOR_NAMES.get(_sector, "炮位"), _slot + 1]
		if float(_turret_health.get(key, 0)) <= 0:
			hint = "%s已失守，仅观察。　2 左舷　3 右舷　4 顶部　1 回舰桥" % seat
		elif _main_control:
			if key == "main": seat = str(progression.main_variants[progression.main_variant].display_name)
			var trigger := "按住左键照射，松开即停" if key == "main" and progression.main_variant == "beam" else "左键单击发射"
			hint = "%s接管中　·　%s　·　右键交还自动" % [seat, trigger if not opening else "鼠标瞄准，出发后可开火"]
		elif _view_index == 0:
			hint = "视角：舰桥　·　右键接管主炮\n观察：2 左舷　3 右舷　4 顶部　5 舰尾　·　中键选屏"
		else:
			hint = "%s观察中　·　右键接管　·　Q/E 换炮　·　1 回舰桥" % seat
	return hint + ("\n空格出发" if opening else "")

func _show_monitor_menu(sector: String, pointer: Vector2) -> void:
	super._show_monitor_menu(sector, pointer)
	for i in range(loadout[sector].size()):
		var button := _monitor_menu.find_child("Slot%d" % i, true, false) as Button
		if button != null:
			var id: String = loadout[sector][i]
			if not id.is_empty():
				button.text = button.text.replace(id, LOADOUT_UI.display_name(id))

func is_turret_jammed(key: String) -> bool:
	return float(_jammed.get(key, 0.0)) > 0.0

func _show_sector_readout() -> bool:
	return voyage_phase == "battle" and _wave_active() and _view_index != 0 and not _refit.visible

func _update_battle_status() -> void:
	super._update_battle_status()
	if not is_instance_valid(_sector_readout): return
	_sector_readout.hide()
	if _uses_voyage() and _wave_active():
		var affected := PackedStringArray()
		for key in _jammed:
			if _starting_mounts.has(key) and _live_jam_mount(key): affected.append(_starting_mounts[key].name)
		for i in range(0, affected.size(), 2):
			_battle_status.text += ("\n受干扰：" if i == 0 else "\n　　　　") + "、".join(affected.slice(i, i + 2))
		if voyage_phase == "battle":
			_battle_status.visible = _view_index == 0 and not _refit.visible
		if _show_sector_readout():
			var sector_bearing: String = {"port":"左舷","starboard":"右舷","dorsal":"上方"}.get(_sector,"舰尾")
			var seat := "舰尾监控  /  仅观察"
			if _view_index != 7:
				var key := "%s_%d" % [_sector,_slot]
				var name_:String = "%s %d 号" % [SECTOR_NAMES.get(_sector,"炮位"),_slot+1]
				seat = "%s  /  耐久 %.0f" % [name_,_turret_health.get(key,0.0)]
				if affected.has(name_): affected.remove_at(affected.find(name_)); affected.insert(0,name_)
			_sector_readout.present(seat, sector_bearing, _local_contacts, affected)
	_battle_status.text += _contacts

## Reject a lower-ranked notice without extending the current notice's lifetime.
func _combat_notice(message: String, rank: int, seconds: float) -> void:
	if _uses_voyage() and _notice_time > 0.0 and rank < _notice_rank: return
	_notice_rank = rank
	_hit_notice.text = message
	_notice_time = seconds

func _audible_shot(node: Node) -> void:
	if not _wave_active(): return
	if node == _alternate_main.beam:
		_note_fired("main")
		bridge_audio.fired(true)
	elif node.get_script() == TRIAL_PROJECTILE:
		_note_fired(str(node.auto_source))
		bridge_audio.fired(false)

func _note_fired(key: String) -> void:
	if _starting_mounts.has(key) and _starting_mounts[key].has("previous_model"):
		_starting_mounts[key].fired = true

func _apply_jam(key: String) -> void:
	if not _wave_active() or not _live_jam_mount(key): return
	if bridge_audio and not is_turret_jammed(key): bridge_audio.warn_mount(key, false)
	if _starting_mounts.has(key): _starting_mounts[key].jammed = true
	_jammed[key] = float(progression.support_trial.jammer_duration)
	_update_battle_status()
	if not is_instance_valid(_jam_cues.get(key)):
		var joints: Array = $TrialAutoTurrets._joints(key)
		var mount := joints[1] as Node3D
		if mount != null:
			_jam_cues[key] = preload("res://features/gameplay/interference_visual.gd").create(mount, 2.0, true)
	var mount_name := "主炮"
	if key != "main":
		var parts := key.split("_")
		mount_name = "%s %d 号" % [SECTOR_NAMES[parts[0]], int(parts[1]) + 1]
	_combat_notice("%s受干扰：自动射击减慢，手动可用" % mount_name, NoticeRank.JAM, 2.0)

func _clear_jam() -> void:
	for cue in _jam_cues.values():
		if is_instance_valid(cue): cue.queue_free()
	_jam_cues.clear()
	_jammed.clear()

func _register_drone(enemy: Node3D) -> void:
	if not _wave_active():
		enemy.queue_free()
		return
	var id := enemy.get_instance_id()
	_alive[id] = true
	_enemy_total += 1
	enemy.damaged.connect(_wave_enemy_damaged.bind(id, _generation))

func _wave_active() -> bool:
	return _battle_state == "active" and progression.active

func _remove_enemies() -> void:
	_alive.clear()
	for enemy in $Interceptors.get_children():
		$Interceptors.remove_child(enemy)
		enemy.queue_free()

func _clear_shots() -> void:
	_alternate_main.clear()
	_clear_jam()
	for child in $TrialProjectiles.get_children():
		child.set_physics_process(false)
		child.queue_free()
	if is_instance_valid(enemy_factory):
		for child in enemy_factory.get_children():
			child.set_physics_process(false)
			child.queue_free()

## Preview the same recipe without consuming the committed random history.
func preview_next_wave() -> Dictionary:
	if not is_instance_valid(enemy_factory) or progression.active: return {}
	var context := {"cleared_total": progression.cleared_total, "enemy_first_wave": {"bomber": int(progression._wave.bomber_start_crisis), "armored": int(progression.armored_trial.first_wave), "jammer": int(progression.support_trial.jammer_first_wave), "drone_carrier": int(progression.support_trial.carrier_first_wave)}}
	var index: int = progression.wave_index + 1
	var selection: Dictionary = tactical.resolve(index, enemy_factory, _tactical_override, context)
	var wave: Dictionary = progression.compose(index)
	if selection.is_empty() or wave.is_empty(): return {}
	if not _tactical_override.is_empty():
		for kind in BASE_KINDS: wave[kind] = 0
		wave.total = 0
	for group in selection.get("recipe", {}).get("groups", []):
		wave[group.kind] = int(wave.get(group.kind, 0)) + int(group.count)
		wave.total += int(group.count)
	wave["tactical"] = selection
	return wave

func _start_trial_battle() -> void:
	if not is_instance_valid(enemy_factory) or _battle_state != "preparing" or _voyage_timer >= 0.0 or (_refit != null and _refit.visible):
		return
	var wave := preview_next_wave()
	if wave.is_empty():
		_hit_notice.text = "战术配置错误，未开战：" + tactical.error
		_notice_time = 8.0
		push_error(tactical.error)
		return
	var legacy_counts: Dictionary = progression.start_wave()
	if legacy_counts.is_empty(): return
	var selection: Dictionary = wave.tactical
	_generation += 1
	_remove_enemies()
	_clear_shots()
	_destroyed_count = 0
	_enemy_total = int(wave.total)
	_wave_index = progression.wave_index
	for key in _turret_health:
		var cfg: Dictionary = {} if key == "main" else loadout_bridge.config(key)
		_turret_health[key] = trial_main_hp if key == "main" else float(cfg.get("hp", trial_sub_hp))
	_sync_wreck_visuals()
	_update_battle_status()
	$TrialAutoTurrets.cooldowns.clear()
	_battle_state = "active"
	_combat_started = true

	var groups: Array = []
	_tactical_hint = ""
	if not selection.legacy:
		groups = selection.recipe.groups
		var labels := {"front": "前方", "port": "左舷", "starboard": "右舷", "dorsal": "上方"}
		var threats: Array[String] = []
		for group in groups:
			if not labels[group.direction] in threats: threats.append(labels[group.direction])
		_tactical_hint = "%s · 初次接触：%s" % [selection.recipe.name, "、".join(threats)]

	var index := 0
	if _tactical_override.is_empty():
		for kind in ["interceptor", "bomber", "armored", "jammer", "drone_carrier"]:
			for i in range(int(legacy_counts[kind])):
				var angle := TAU * float(index) / float(legacy_counts.total)
				var distance := float(progression.armored_trial.spawn_distance) if kind == "armored" else 78.0
				var position := Vector3(sin(angle) * distance, 12.0 + 4.0 * (index % 2), 7.0 - cos(angle) * distance)
				if not _spawn_wave_member(kind, position, float(wave.hp_scale), "", ""):
					_abort_wave_spawn()
					return
				index += 1
	for group in groups:
		for i in range(int(group.count)):
			var distance := float(progression.armored_trial.spawn_distance) if group.kind == "armored" else 78.0
			var position: Vector3 = tactical.spawn_position(group.direction, i, int(group.count), distance, $Ship)
			if not _spawn_wave_member(group.kind, position, float(wave.hp_scale), group.direction, group.target, group.get("target_policy", "initial")):
				_abort_wave_spawn()
				return
	tactical.commit_selection(selection)
	if _uses_voyage():
		_starting_mounts = LOGBOOK.snapshot(progression.main_variant, loadout_bridge.slots, _turret_health)
		REFIT_NOTES.link_departures(_starting_mounts, last_damage_report)
		_disabled_order.clear()
		last_damage_report.clear()
		_set_voyage_phase("battle")
	_wave_reward_summary = ""
	_hit_notice.text = "第 %d 波开始" % _wave_index
	_notice_time = 1.5
	_update_instructions()
	playable_wave_started.emit(_wave_index, wave)

func _spawn_wave_member(kind: String, position: Vector3, hp_scale: float, direction: String, intent: String, policy := "initial") -> bool:
	var enemy: Node3D = enemy_factory.spawn_enemy(kind, position, $Interceptors)
	if enemy == null:
		return false
	if not enemy.has_signal("damaged") or not enemy.has_method("take_trial_damage") or not "max_hp" in enemy or not "hp" in enemy or not "_target_key" in enemy:
		enemy.queue_free()
		return false
	enemy.max_hp *= hp_scale
	enemy.hp = enemy.max_hp
	if not direction.is_empty():
		enemy.set_meta("spawn_direction", direction)
		enemy.set_meta("target_intent", intent)
		enemy.set_meta("target_policy", policy)
		var provider: Callable = _find_trial_target
		if kind == "jammer":
			provider = enemy.target_provider
		elif policy == "sustained" and intent != "auto" and kind != "drone_carrier":
			if not "target_provider" in enemy:
				enemy.queue_free()
				return false
			provider = _find_sustained_target.bind(intent)
			enemy.target_provider = provider
		var preferred := "" if intent == "auto" else ("main" if intent == "main" else intent + "_0")
		var target: Dictionary = provider.call(position, preferred)
		if not target.is_empty(): enemy._target_key = target.key
	var id := enemy.get_instance_id()
	_alive[id] = true
	enemy.damaged.connect(_wave_enemy_damaged.bind(id, _generation))
	if enemy.has_signal("shield_impact"):
		enemy.shield_impact.connect(_wave_shield_impact.bind(id, _generation))
	return true

## Only comparable ranges compete on recent use; explicit wave focus takes priority.
@export_range(0.0, 30.0, 1.0) var jammer_variety_distance := 14.0

func _live_jam_mount(key: String) -> bool:
	return float(_turret_health.get(key, 0.0)) > 0.0 and (key == "main" or not str(loadout_bridge.slots.get(key, {}).get("variant", "")).is_empty())

func _find_jammer_target(origin: Vector3, preferred: String, enemy: Node3D) -> Dictionary:
	if not _wave_active(): return {}
	var focus := str(enemy.get_meta("target_intent", "auto"))
	if enemy.get_meta("target_policy", "initial") != "sustained" and not enemy.jam_shot_order.is_empty(): focus = "auto"
	# Keep aiming between launches; a recovered sustained sector may still reclaim the lock.
	if _live_jam_mount(preferred) and (focus == "auto" or preferred == focus or preferred.begins_with(focus + "_")):
		return {"key": preferred, "position": _turret_position(preferred)}
	var nearest := INF
	var candidates := {}
	var has_focus := false
	for key: String in _turret_health:
		if not _live_jam_mount(key): continue
		var focused := key == focus or key.begins_with(focus + "_")
		if has_focus and not focused: continue
		var pos := _turret_position(key)
		var distance := origin.distance_to(pos)
		if focused and not has_focus:
			has_focus = true
			nearest = INF
			candidates.clear()
		nearest = minf(nearest, distance)
		candidates[key] = {"key":key, "position":pos, "distance":distance}
	if candidates.has(preferred): return candidates[preferred]
	var chosen := ""
	var oldest := -1
	for key: String in candidates:
		var distance: float = candidates[key].distance
		if distance > nearest + jammer_variety_distance: continue
		var age: int = enemy.jam_shot_order.find(key) # Never fired upon sorts before the oldest shot.
		if chosen.is_empty() or age < oldest or (age == oldest and distance < float(candidates[chosen].distance)):
			oldest = age
			chosen = key
	return candidates.get(chosen, {})

## Keep the sector preference separate from the flight's transient target key.
func _find_sustained_target(origin: Vector3, preferred: String, intent: String) -> Dictionary:
	var candidate := ""
	var nearest := INF
	for key in _turret_health:
		if (key == "main" if intent == "main" else key.begins_with(intent + "_")) and float(_turret_health[key]) > 0.0:
			var distance: float = origin.distance_squared_to(_turret_position(key))
			if distance < nearest:
				nearest = distance
				candidate = key
	if not candidate.is_empty():
		return _find_trial_target(origin, candidate)
	return _find_trial_target(origin, preferred)

func _abort_wave_spawn() -> void:
	push_error("Wave spawn failed; aborting without credit")
	progression.exit_battle()
	progression.wave_index -= 1
	_battle_state = "preparing"
	_combat_started = false
	_tactical_hint = ""
	_remove_enemies()
	_clear_shots()
	_hit_notice.text = "敌机生成失败，未开战"
	_notice_time = 8.0
	_update_instructions()

func _wave_shield_impact(remaining: float, broken: bool, source: String, id: int, generation: int) -> void:
	if not _wave_active() or generation != _generation or not _alive.has(id):
		return
	if _uses_voyage() and not broken and not source.is_empty(): return
	var actor := "自动炮" if not source.is_empty() else "手动炮"
	_combat_notice(actor + ("击破重甲护盾！" if broken else "命中重甲护盾！剩余 %.0f" % remaining), NoticeRank.SHIELD_BREAK if broken else NoticeRank.ROUTINE, 1.5)

func _wave_enemy_damaged(hp: float, destroyed: bool, source: String, id: int, generation: int) -> void:
	if not _wave_active() or generation != _generation or not _alive.has(id):
		return
	if destroyed:
		_alive.erase(id)
	_destroyed_count += 1 if destroyed else 0
	if not _uses_voyage() or destroyed or source.is_empty():
		_combat_notice(("自动炮" if not source.is_empty() else "手动炮") + ("击毁！" if destroyed else "命中！目标剩余 %.0f" % hp), NoticeRank.ROUTINE, 1.5)
	if destroyed and _alive.is_empty():
		_finish_trial_wave()

func _describe_wave_rewards(upgrade: String, unlocked: Array) -> String:
	var lines := PackedStringArray()
	if not upgrade.is_empty():
		var note := "已生效" if progression.main_variant == "standard" else "切回标准主炮时生效"
		lines.append("%s：%s" % [note, upgrade])
	for reward in unlocked:
		var id := str(reward.id)
		if reward.kind == "main_variant":
			lines.append("已入库，未装配：%s（B 选择主炮）" % progression.main_variants[id].display_name)
		elif reward.kind == "variant":
			var info: Dictionary = progression.variant_info(id)
			lines.append("已入库，未装配：%s（B 可换装）" % str(info.display_name).trim_suffix("（试验）"))
		elif reward.kind == "slot":
			var slot: Dictionary = progression.slot_info(id)
			lines.append("新炮位：%s 2 号（空槽）" % SECTOR_NAMES[slot.sector])
	return "\n".join(lines)

func _finish_trial_wave() -> void:
	if not _wave_active() or not _alive.is_empty():
		return
	var finished: int = progression.wave_index
	if not progression.clear_wave():
		return
	if _uses_voyage():
		last_damage_report = LOGBOOK.finish(_starting_mounts, _turret_health)
		_starting_mounts.clear()
	var upgrade := _standard_upgrade_label(progression.crisis_cleared)
	_wave_reward_summary = _describe_wave_rewards(upgrade, progression.consume_fresh_unlocks())
	_battle_state = "preparing"
	_combat_started = false
	_wave_index = finished + 1
	_clear_shots()
	_remove_enemies()
	_sector = ""
	_set_view(0)
	_set_ui_mode(false)
	_hit_notice.text = ""
	_notice_time = 0.0
	_set_voyage_phase("cruise", disengage_seconds)
	_update_instructions()
	playable_wave_cleared.emit(finished)

func _apply_enemy_damage(key: String, amount: float) -> void:
	# The parent calls _end_trial_battle synchronously on the final lethal hit.
	var before := float(_turret_health.get(key, 0.0))
	if _wave_active() and before > 0 and amount >= before and _starting_mounts.has(key) and not str(_starting_mounts[key].model).is_empty():
		_disabled_order.append(_starting_mounts[key].name)
	super._apply_enemy_damage(key, amount)
	if before > 0.0 and float(_turret_health.get(key, before)) <= 0.0:
		_sync_wreck_visuals()
	# The final hit enters defeat synchronously; sound its loss after the phase clears old voices.
	if bridge_audio and before > 0.0 and float(_turret_health.get(key, 0.0)) <= 0.0:
		bridge_audio.warn_mount(key, true)
	if _wave_active() and before > 0.0 and float(_turret_health.get(key, 0.0)) <= 0.0:
		# The base writes the identified disabled mount. Keep it above ordinary combat feedback.
		_combat_notice(_hit_notice.text, NoticeRank.LOST, 2.5)
	if key == "main" and float(_turret_health.get("main", 0.0)) <= 0.0:
		_alternate_main.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(_alternate_main):
		_space_held = false
		_alternate_main.release_trigger()

func _end_trial_battle(result: String) -> void:
	if _battle_state != "active":
		return
	progression.exit_battle()
	super._end_trial_battle(result)
	_starting_mounts.clear()
	last_damage_report.clear()
	_wave_reward_summary = ""
	_tactical_hint = ""
	_hit_notice.text = ""
	_notice_time = 0.0
	_set_voyage_phase("defeat")
	if _uses_voyage() and result == "defeat":
		_monitor_menu.hide()
		_set_view(0)
		_set_ui_mode(true)
		var recap := "在装炮位全部失守，货船已无法还击。"
		if not _disabled_order.is_empty():
			recap = "炮位失守顺序"
			# Keep each mount name intact, even with all seven mounts fitted.
			for first in range(0, _disabled_order.size(), 3):
				var row: String = " → ".join(_disabled_order.slice(first, first + 3))
				recap += "\n" + row + (" →" if first + 3 < _disabled_order.size() else "")
		_battle_result.text = "货运航程中断　/　第 %d 波\n%s\n已通过 %d 段　·　本波击毁 %d 架\nR　重开航程，返回出发单" % [_wave_index, recap, progression.crisis_cleared, _destroyed_count]
	_clear_shots()
	_remove_enemies()

func _input(event: InputEvent) -> void:
	if voyage_phase == "docked" and dock_console and dock_console.visible:
		# The HUD receives mouse/Tab/Enter through GUI dispatch, never through combat.
		if event is InputEventKey and event.keycode == KEY_SPACE:
			var fresh:bool = event.pressed and not _space_held and not event.echo
			_space_held = event.pressed
			if fresh and dock_console.page == "berth" and not dock_console.busy: _start_trial_battle()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo:
			if bridge_audio and bridge_audio.handle_key(event): get_viewport().set_input_as_handled()
			elif event.keycode == KEY_F8 and not dock_console.busy:
				if _save_berth(): get_tree().quit()
				get_viewport().set_input_as_handled()
			elif event.keycode in [KEY_B, KEY_ESCAPE]:
				if not dock_console.busy:
					if event.keycode == KEY_ESCAPE: dock_console.overview()
					else: dock_console.open_rack()
				get_viewport().set_input_as_handled()
		return
	if _checkpoint_key(event):
		get_viewport().set_input_as_handled()
		return
	if bridge_audio and bridge_audio.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	if _uses_voyage() and event is InputEventKey and event.keycode == KEY_SPACE:
		var repeat_press: bool = _space_held or event.echo
		_space_held = event.pressed
		if is_instance_valid(_refit) and not _refit.visible:
			get_viewport().set_input_as_handled()
			if event.pressed and not repeat_press:
				if _voyage_timer >= 0.0: _advance_transit()
				elif _battle_state == "preparing": _start_trial_battle()
			return
	if (_voyage_timer >= 0.0 or voyage_phase == "docked") and not _refit.visible and event is InputEventMouseMotion and not _ui_mode and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Look around without acquiring or aiming a mount while the ship is resting.
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-85.0), deg_to_rad(85.0))
		_apply_rotation()
		get_viewport().set_input_as_handled()
		return
	if _voyage_timer >= 0.0:
		get_viewport().set_input_as_handled()
		return
	if voyage_phase == "docked" and not _refit.visible:
		if event is InputEventKey and event.keycode == KEY_B and event.pressed and not event.echo: _open_refit()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2 and _can_open_test_bench():
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file.call_deferred("res://features/test_bench/test_bench.tscn")
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_alternate_main.release_trigger()
	if _battle_state != "active" and _battle_state != "preparing" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_restart_playable()
		return
	var was_following := _sub_follow_active
	var had_cursor := _ui_mode
	super._input(event)
	if had_cursor != _ui_mode and _uses_voyage(): _update_instructions()
	if _alternate_main.trial != null: _alternate_main.reconcile_control()
	if was_following and not _sub_follow_active:
		_apply_rotation()

func _restart_playable() -> void:
	_disabled_order.clear()
	_starting_mounts.clear()
	last_damage_report.clear()
	_tactical_hint = ""
	_tactical_override = ""
	_hit_notice.text = ""
	_notice_time = 0.0
	_wave_reward_summary = ""
	_generation += 1
	_manual_cooldowns.clear()
	progression.restart_run()
	_refit.current_main = progression.main_variant
	# Reconcile only mounts invalidated by restarting; retain all legal choices.
	for sector: String in loadout:
		for index in range(loadout[sector].size()):
			var slot := sector + ("2" if index == 1 else "")
			var restored: String = progression.equipped(slot)
			if REFIT_VARIANTS.get(loadout[sector][index], "") == restored: continue
			if restored.is_empty():
				loadout_bridge.uninstall(sector, index)
				_on_refit_changed(sector, index, "")
			else:
				loadout_bridge.install(sector, index, "point_defense", "flak")
				_on_refit_changed(sector, index, "point_defense")
	tactical.begin_run()
	_clear_shots()
	_remove_enemies()
	_wave_index = 1
	_destroyed_count = 0
	_enemy_total = 0
	_battle_state = "preparing"
	_combat_started = false
	_battle_result.text = ""
	for key in _turret_health:
		var cfg: Dictionary = {} if key == "main" else loadout_bridge.config(key)
		_turret_health[key] = trial_main_hp if key == "main" else float(cfg.get("hp", trial_sub_hp))
	_sync_wreck_visuals()
	_update_battle_status()
	_sector = ""
	_set_ui_mode(false)
	_set_view(0)
	_set_voyage_phase("cruise")
