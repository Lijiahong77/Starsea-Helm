extends "res://features/gameplay/playable.gd"
## Only the bench owns this adapter. Real runs keep their ordinary unlock checks.
class LabProgress extends "res://features/gameplay/progression_adapter.gd":
	# Change the gate input only; the live adapter still validates each model and slot.
	func _unlock_count() -> int: return 0x7fffffff
	func is_variant_unlocked(id: String) -> bool: return not variant_info(id).is_empty()

var specific := true
var sample: Node3D
var trial_caption := ""
const COUNTER_CASES := {-1:"左舷双炮 · 远目标", -2:"重甲死角 · 主炮＋右舷幸存", -3:"重甲死角 · 仅主炮幸存"}
var counter_case := 0
var port_shots := [0, 0]

func _uses_voyage() -> bool:
	return false

func _init() -> void:
	progression = LabProgress.new()

func begin(c: Dictionary) -> bool:
	if COUNTER_CASES.has(int(c.wave)): return _begin_counter_case(int(c.wave))
	specific = int(c.wave) == 0
	# Wave difficulty and the selected standard gun growth are independent controls.
	progression.wave_index = maxi(0, int(c.wave) - 1)
	progression.cleared_total = progression.wave_index
	progression.crisis_cleared = c.growth
	tactical.begin_run(71011)
	var secondary: bool = not progression.main_variants.has(c.weapon)
	trial_caption = ("自选靶场" if specific else "第 %d 波" % c.wave) + "　·　" + (str(progression.variant_info(REFIT_VARIANTS[c.weapon]).display_name) if secondary else str(progression.main_variants[c.weapon].display_name))
	if secondary:
		_equip_model("port", 0, c.weapon)
		if loadout.port[0] != c.weapon: return false
	elif not equip_main_variant(c.weapon): return false
	trial_auto_enabled = c.auto_fire
	if not specific:
		super._start_trial_battle()
		if not _wave_active(): return false
	else:
		# Target range: use the real factory and combat state, not a mock damage loop.
		progression.active = true
		_battle_state = "active"
		_combat_started = true
		_enemy_total = c.count
	if secondary: _select_sector("port", 0)
	else: _set_view(0)
	_set_ui_mode(false)
	# Seat the tester on the chosen weapon; no need to hunt for its monitor.
	_main_control = not bool(c.auto_fire)
	$Overlay/Crosshair.visible = _main_control
	if secondary:
		_clamp_sub_aim()
		_sub_follow_active = _main_control
		_aim_sub_gun()
	else:
		_aim_main_gun(_yaw, _pitch)
	_apply_rotation()
	if specific:
		var origin := main_muzzle.global_position
		var dir := main_muzzle.global_basis.y.normalized()
		if secondary:
			var adapter = loadout_bridge.slots.port_0.adapter
			adapter.sync_joints()
			var pose: Dictionary = adapter.muzzle_pose(0)
			origin = pose.position
			dir = pose.direction
		# Isolate the selected mount even when testing its auto controller.
		for id in _turret_health:
			if id != ("port_0" if secondary else "main"): _turret_health[id] = 0.0
		var side := dir.cross(Vector3.UP).normalized()
		for i in range(c.count):
			var pos: Vector3 = origin + dir * float(c.distance) + side * (i - floori(float(c.count) / 2.0)) * 4.0
			if not _spawn_wave_member(c.enemy, pos, 1.0, "", ""): return false
			var e := $Interceptors.get_child(-1) as Node3D
			if i == floori(float(c.count) / 2.0): sample = e
			if c.stationary: e.set_physics_process(false)
	_update_battle_status()
	_update_instructions()
	return true

## Controlled starts, not reconstructions of unknown screenshot coordinates. Once
## spawned the enemy uses its real flight, damage, and firing controllers.
func _begin_counter_case(id: int) -> bool:
	counter_case = id
	trial_caption = COUNTER_CASES[id]
	specific = true
	var dual := id == -1
	_equip_model("port", 1, "point_defense")
	if loadout.port[1] != "point_defense": return false
	for key in _turret_health:
		if dual:
			if key not in ["port_0", "port_1"]: _turret_health[key] = 0.0
		else:
			_turret_health[key] = 35.0 if key == "main" else (65.0 if key == "starboard_0" and id == -2 else 0.0)
	trial_auto_enabled = true
	progression.active = true
	_battle_state = "active"
	_combat_started = true
	_enemy_total = 1
	var offset := Vector3(-88.0, 9.0, -20.0) if dual else Vector3(-46.0, 8.0, 17.0)
	if not _spawn_wave_member("armored", _turret_position("main") + offset, 1.0, "", ""): return false
	sample = $Interceptors.get_child(-1)
	if dual:
		sample.set_physics_process(false) # Fixed point: isolates the two mounts, not enemy AI.
		_select_sector("port", 0)
		$TrialProjectiles.child_entered_tree.connect(_count_port_shot)
	else:
		_set_view(0)
		_main_control = true
		$Overlay/Crosshair.show()
		_aim_main_gun(_yaw, _pitch)
	_set_ui_mode(false)
	_update_battle_status()
	_update_instructions()
	return true

func _count_port_shot(shot: Node) -> void:
	if "auto_source" not in shot: return
	if shot.auto_source == "port_0": port_shots[0] += 1
	if shot.auto_source == "port_1": port_shots[1] += 1

func _finish_trial_wave() -> void:
	if not specific:
		super._finish_trial_wave()
		return
	if not _alive.is_empty() or not _wave_active(): return
	progression.exit_battle()
	_battle_state = "range_done"
	_combat_started = false
	_clear_shots()
	_battle_result.text = "目标已清空　·　F3 再测一次"

func _input(event: InputEvent) -> void:
	# The shell owns replay and configuration; never start a stray normal wave.
	if event is InputEventKey and event.keycode in [KEY_F2, KEY_F3, KEY_B, KEY_R, KEY_SPACE]: return
	super._input(event)

func _update_instructions() -> void:
	super._update_instructions()
	if instructions == null or trial_caption.is_empty(): return
	var action := "右键接管或交还　·　1 舰桥 / 2 左舷 / 3 右舷 / 4 顶部"
	if _main_control and _view_index == 0:
		match progression.main_variant:
			"starburst": action = "左键发射，命中敌机或护盾时爆炸"
			"beam": action = "按住左键照射，松开即停；准星条耗尽后冷却，按住可续射"
			_: action = "移动鼠标瞄准，左键发射"
	elif _main_control: action = "移动鼠标瞄准，左键发射；右键交还"
	instructions.text = "%s\n%s" % [trial_caption, action] if _wave_active() else "%s　·　试验已结束" % trial_caption
