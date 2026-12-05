extends "res://whitebox_view.gd"
## Isolated wave/enemy integration. Loadout and turret systems remain the base trial.
signal playable_wave_started(index: int, composition: Dictionary)
signal playable_wave_cleared(index: int)
const FACTORY = preload("res://integration_playable/factory.gd")
const PROGRESSION = preload("res://integration_playable/progression_adapter.gd")
const LOADOUT_BRIDGE = preload("res://integration_loadout/loadout_bridge.gd")
const LOADOUT_UI = preload("res://integration_loadout/loadout_ui.gd")
const AUTO_BRIDGE = preload("res://integration_playable/auto_lead.gd")
var loadout_bridge: Node
## Trial-only per-physical-mount manual timers; switching control never clears them.
var _manual_cooldowns := {}
var _main_manual_interval := 0.0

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
@export_range(1.0, 1.3, 0.01) var monitor_size := 1.08
@export_range(-15.0, 15.0, 1.0) var monitor_tilt_degrees := -5.0
@export_range(0.0, 0.3, 0.005) var monitor_outer_spacing := 0.08
@export_range(0.0, 0.3, 0.005) var monitor_inner_spacing := 0.025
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
	_refit.name = "LoadoutUI"
	$Overlay.add_child(_refit)
	_refit.closed.connect(_close_refit)
	_refit.equip_requested.connect(_equip_model)

func _equip_model(sector: String, index: int, model_id: String) -> void:
	if _battle_state != "preparing" or not is_instance_valid(loadout_bridge):
		return
	var variants := {"point_defense": "flak", "rapid": "gatling", "spread": "spread", "area": "area", "heavy": "heavy", "interference": "interference", "anti_air": "anti_air"}
	if not model_id.is_empty() and not variants.has(model_id):
		return
	var variant: String = variants.get(model_id, "")
	var progression_slot := sector + ("2" if index == 1 else "")
	if not progression.is_slot_unlocked(progression_slot) or (not variant.is_empty() and not progression.is_variant_unlocked(variant)):
		if model_id in ["spread", "area", "heavy", "interference", "anti_air"] and not progression.is_variant_unlocked(variant):
			_refit.selection.text = "试验炮需累计清空 %d 波" % int(progression.variant_info(variant).unlock_at_crisis)
		else:
			_refit.selection.text = "炮位或试验规则尚未解锁"
		return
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
var progression = PROGRESSION.new()
var enemy_factory: Node3D
var _alive := {}
var _generation := 0
var _jammed := {}
var _jam_cues := {}
var tactical = preload("res://integration_playable/tactical_waves.gd").new()
var _tactical_override := ""
var _tactical_hint := ""

## Explicit controlled-preview hook; ordinary play uses the configured sequence.
func set_tactical_trial_override(id: String) -> void:
	_tactical_override = id

func _ready() -> void:
	if not Engine.is_editor_hint():
		_place_bridge_monitors()
	loadout = {"port": ["point_defense", ""], "starboard": ["point_defense", ""], "dorsal": ["point_defense", ""]}
	super._ready()
	if Engine.is_editor_hint():
		return
	loadout_bridge = LOADOUT_BRIDGE.new()
	_main_manual_interval = float(progression._read(progression.TURRET_PATH).get("main_gun", {}).get("manual_fire_interval", 0.0))
	loadout_bridge.name = "LoadoutBridge"
	add_child(loadout_bridge)
	if not loadout_bridge.setup($Ship):
		push_error("Loadout slot binding failed")

	for sector in ["port", "starboard", "dorsal"]:
		if not loadout_bridge.install(sector, 0, "point_defense", "flak"):
			push_error("Initial turret model failed: " + sector)
	var old_auto := get_node("TrialAutoTurrets")
	remove_child(old_auto)
	old_auto.queue_free()
	var new_auto = AUTO_BRIDGE.new()
	new_auto.name = "TrialAutoTurrets"
	new_auto.trial = self
	new_auto.bridge = loadout_bridge
	add_child(new_auto)
	# Base sample enemies use the old attack handler: remove them, never connect both.
	_remove_enemies()
	_destroyed_count = 0
	_enemy_total = 0
	enemy_factory = FACTORY.new()
	enemy_factory.target_provider = _find_trial_target
	enemy_factory.battle_enabled = _wave_active
	enemy_factory.projectile_damage = trial_enemy_damage
	enemy_factory.turret_hit.connect(_apply_enemy_damage)
	enemy_factory.drone_spawned.connect(_register_drone)
	enemy_factory.jammer_hit.connect(_apply_jam)
	add_child(enemy_factory)
	_battle_state = "preparing"
	_combat_started = false
	_update_instructions()

func _manual_ready(key: String) -> bool:
	if float(_manual_cooldowns.get(key, 0.0)) > 0.0:
		_hit_notice.text = "装填中"
		_notice_time = 0.5
		return false
	return true

func _fire_main_gun() -> Node3D:
	if _battle_state != "active" or float(_turret_health.get("main", 0.0)) <= 0.0 or not _manual_ready("main"):
		return null
	var shot := super._fire_main_gun()
	if shot != null:
		_manual_cooldowns["main"] = maxf(0.0, _main_manual_interval)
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
	for key in _manual_cooldowns:
		_manual_cooldowns[key] = maxf(0.0, float(_manual_cooldowns[key]) - delta)
	for key in _jammed.keys():
		_jammed[key] = maxf(0.0, float(_jammed[key]) - delta)
		if float(_jammed[key]) <= 0.0:
			_jammed.erase(key)
			if is_instance_valid(_jam_cues.get(key)): _jam_cues[key].queue_free()
			_jam_cues.erase(key)
	if is_instance_valid(loadout_bridge):
		loadout_bridge.sync_visuals()
	_update_takeover_reticle()

func _update_instructions() -> void:
	super._update_instructions()
	if instructions != null:
		for id in LOADOUT_UI.IDS:
			instructions.text = instructions.text.replace(id, LOADOUT_UI.display_name(id))
		if _battle_state == "active" and not _tactical_hint.is_empty():
			instructions.text += "\n" + _tactical_hint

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

func _apply_jam(key: String) -> void:
	if not _wave_active() or float(_turret_health.get(key, 0.0)) <= 0.0: return
	_jammed[key] = float(progression.support_trial.jammer_duration)
	if not is_instance_valid(_jam_cues.get(key)):
		var joints: Array = $TrialAutoTurrets._joints(key)
		var mount := joints[1] as Node3D
		if mount != null:
			_jam_cues[key] = preload("res://integration_playable/interference_visual.gd").create(mount, 2.0)
	_hit_notice.text = "炮台受干扰：自动射击减慢，手动可用"
	_notice_time = 2.0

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
	_clear_jam()
	for child in $TrialProjectiles.get_children():
		child.set_physics_process(false)
		child.queue_free()
	if is_instance_valid(enemy_factory):
		for child in enemy_factory.get_children():
			child.set_physics_process(false)
			child.queue_free()

func _start_trial_battle() -> void:
	if not is_instance_valid(enemy_factory) or _battle_state != "preparing" or (_refit != null and _refit.visible):
		return
	var context := {"cleared_total": progression.cleared_total, "enemy_first_wave": {"bomber": int(progression._wave.bomber_start_crisis), "armored": int(progression.armored_trial.first_wave), "jammer": int(progression.support_trial.jammer_first_wave), "drone_carrier": int(progression.support_trial.carrier_first_wave)}}
	var selection: Dictionary = tactical.resolve(progression.wave_index + 1, enemy_factory, _tactical_override, context)
	if selection.is_empty():
		_hit_notice.text = "战术配置错误，未开战：" + tactical.error
		_notice_time = 8.0
		push_error(tactical.error)
		return
	var wave: Dictionary = progression.start_wave()
	if wave.is_empty():
		return
	_generation += 1
	_remove_enemies()
	_clear_shots()
	_destroyed_count = 0
	_enemy_total = int(wave.total)
	_wave_index = progression.wave_index
	for key in _turret_health:
		var cfg: Dictionary = {} if key == "main" else loadout_bridge.config(key)
		_turret_health[key] = trial_main_hp if key == "main" else float(cfg.get("hp", trial_sub_hp))
	_update_battle_status()
	$TrialAutoTurrets.cooldowns.clear()
	_battle_state = "active"
	_combat_started = true
	var legacy_counts := wave.duplicate(true)
	var groups: Array = []
	_tactical_hint = ""
	if not selection.legacy:
		groups = selection.recipe.groups
		var labels := {"front": "前方", "port": "左舷", "starboard": "右舷", "dorsal": "上方"}
		var threats: Array[String] = []
		for group in groups:
			if not labels[group.direction] in threats: threats.append(labels[group.direction])
		_tactical_hint = "%s · 增援来自%s" % [selection.recipe.name, "、".join(threats)]
		if _tactical_override.is_empty():
			_enemy_total += int(selection.total)
		else:
			_enemy_total = int(selection.total)
			for kind in ["interceptor", "bomber", "armored", "jammer", "drone_carrier"]: wave[kind] = 0
		for group in groups:
			wave[group.kind] = int(wave.get(group.kind, 0)) + int(group.count)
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
	wave["tactical"] = selection
	wave["total"] = _enemy_total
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
		if policy == "sustained" and intent != "auto" and kind != "drone_carrier":
			if not "target_provider" in enemy:
				enemy.queue_free()
				return false
			enemy.target_provider = _find_sustained_target.bind(intent)
		var preferred := "" if intent == "auto" else ("main" if intent == "main" else intent + "_0")
		var target: Dictionary = enemy.target_provider.call(position, preferred) if policy == "sustained" and intent != "auto" and kind != "drone_carrier" else _find_trial_target(position, preferred)
		if not target.is_empty(): enemy._target_key = target.key
	var id := enemy.get_instance_id()
	_alive[id] = true
	enemy.damaged.connect(_wave_enemy_damaged.bind(id, _generation))
	if enemy.has_signal("shield_impact"):
		enemy.shield_impact.connect(_wave_shield_impact.bind(id, _generation))
	return true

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
	var actor := "自动炮" if not source.is_empty() else "手动炮"
	_hit_notice.text = actor + ("击破重甲护盾！" if broken else "命中重甲护盾！剩余 %.0f" % remaining)
	_notice_time = 1.5

func _wave_enemy_damaged(hp: float, destroyed: bool, source: String, id: int, generation: int) -> void:
	if not _wave_active() or generation != _generation or not _alive.has(id):
		return
	if destroyed:
		_alive.erase(id)
	_destroyed_count += 1 if destroyed else 0
	_hit_notice.text = ("自动炮" if not source.is_empty() else "手动炮") + ("击毁！" if destroyed else "命中！目标剩余 %.0f" % hp)
	_notice_time = 1.5
	if destroyed and _alive.is_empty():
		_finish_trial_wave()

func _finish_trial_wave() -> void:
	if not _wave_active() or not _alive.is_empty():
		return
	var finished: int = progression.wave_index
	if not progression.clear_wave():
		return
	_battle_state = "preparing"
	_combat_started = false
	_wave_index = finished + 1
	_clear_shots()
	_remove_enemies()
	_sector = ""
	_set_view(0)
	_hit_notice.text = "第 %d 波清空！B 改装，空格开始下一波" % finished
	_notice_time = 5.0
	playable_wave_cleared.emit(finished)

func _end_trial_battle(result: String) -> void:
	if _battle_state != "active":
		return
	progression.exit_battle()
	super._end_trial_battle(result)
	_clear_shots()
	_remove_enemies()

func _input(event: InputEvent) -> void:
	if _battle_state != "active" and _battle_state != "preparing" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_restart_playable()
		return
	var was_following := _sub_follow_active
	super._input(event)
	if was_following and not _sub_follow_active:
		_apply_rotation()

func _restart_playable() -> void:
	_generation += 1
	_manual_cooldowns.clear()
	progression.restart_run()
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
	_update_battle_status()
	_sector = ""
	_set_ui_mode(false)
	_set_view(0)
