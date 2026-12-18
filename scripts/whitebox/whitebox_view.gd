@tool
extends Node3D
## 隔离的结构视角试玩。模型和摄像机都可在编辑器场景树中选择。
## 独立白盒试验，不连接正式战斗系统。

@onready var camera: Camera3D = $PlayerCamera
@onready var instructions: Label = $Overlay/Instructions
@onready var main_yaw: Node3D = $Ship.find_child("Main_Yaw", true, false)
@onready var main_pitch: Node3D = $Ship.find_child("Main_Pitch", true, false)
@onready var main_muzzle: Node3D = $Ship.find_child("Main_Muzzle", true, false)

const TRIAL_PROJECTILE = preload("res://scripts/combat/trial_projectile.gd")
const ENEMY_PROJECTILE = preload("res://scripts/combat/trial_enemy_projectile.gd")
const AUTO_TURRETS = preload("res://scripts/combat/trial_auto_turrets.gd")
const REFIT_TRIAL = preload("res://scripts/loadout/refit_trial.gd")

# GLB 对象的命名和坐标来自用户保存版的 Blender 白盒。
# 首尾视角是试摆炮位，可能受船体遮挡；不移动用户模型来掩盖问题。
const VIEWS := [
	["舰桥", Vector3(0.0, 2.43, -1.53), Vector3(0.0, 0.0, -1.0)],
	["左舷前炮", Vector3(-3.586539, 3.429439, 4.552739), Vector3(-0.965863, -0.157991, -0.2053)],
	["右舷前炮", Vector3(4.091956, 3.379879, 4.552739), Vector3(0.965863, -0.157991, -0.2053)],
	["顶部左炮", Vector3(-2.459695, 6.846627, 13.853913), Vector3(0.0, -0.157991, -0.987441)],
	["左舷后炮（可能遮挡）", Vector3(-3.586539, 3.429439, 12.372655), Vector3(-0.965863, -0.157991, -0.2053)],
	["右舷后炮（可能遮挡）", Vector3(4.091956, 3.379879, 12.251814), Vector3(0.965863, -0.157991, -0.2053)],
	["顶部右炮", Vector3(2.353521, 6.846627, 13.853913), Vector3(0.0, -0.157991, -0.987441)],
	["后方观察（无炮位）", Vector3(0.0, 5.0, 21.0), Vector3(0.0, 0.0, 1.0)],
]

# 每面两处候选相机；第二槽默认空置，用改装样机装上后才能切换。
const SECTOR_VIEWS := {"port": [1, 4], "starboard": [2, 5], "dorsal": [3, 6]}
const SECTOR_NAMES := {"port": "左舷", "starboard": "右舷", "dorsal": "顶部"}
const SECTOR_BASE_NAMES := {"port": "Port_Base", "starboard": "Starboard_Base", "dorsal": "Dorsal_Base"}
const SECTOR_PREFIX := {"port": "Port", "starboard": "Starboard", "dorsal": "Dorsal"}
var loadout := {"port": ["速射炮", ""], "starboard": ["速射炮", ""], "dorsal": ["速射炮", ""]}
var _last_slot := {"port": 0, "starboard": 0, "dorsal": 0}
var _sector := ""
var _slot := 0

var _yaw := 0.0
var _pitch := 0.0
var _view_index := 0
const MOUSE_SENSITIVITY := 0.002
@export_range(1.0, 30.0, 1.0) var monitor_fps := 10.0
var _feed_elapsed := 0.0
var _feeds: Array[SubViewport] = []
var _main_control := false
var _sub_follow_active := false
var _ui_mode := false
var _monitor_menu: PanelContainer
var _refit: Control
var _hit_notice: Label
var _notice_time := 0.0
var _destroyed_count := 0
## 以下耐久和伤害仅用于独立试玩，不会改写正式工程配置。
@export var trial_main_hp := 200.0
@export var trial_sub_hp := 80.0
@export var trial_enemy_damage := 5.0
## 自动炮为独立白盒试验，数值与正式炮塔配置无绑定。
@export var trial_auto_enabled := true
@export_range(0.2, 10.0, 0.1) var trial_auto_interval := 2.0
@export_range(0.1, 50.0, 0.1) var trial_auto_damage := 3.0
@export_range(1.0, 300.0, 1.0) var trial_auto_range := 100.0
@export_range(1.0, 500.0, 1.0) var trial_auto_projectile_speed := 80.0
var _turret_health := {}
var _battle_state := "preparing"
var _combat_started := false
var _enemy_total := 0
var _wave_index := 1
var _wave_templates: Array[Node] = []
var _battle_status: Label
var _battle_result: Label
## 水平射界为中心两侧各自的角度；数值先供试玩，可在编辑器调整。
@export_range(1.0, 75.0, 1.0) var main_yaw_limit_degrees := 50.0
## 舰桥主炮下俯先收至 5° 供试玩；左右舷和顶部炮单独保留原值。
@export_range(0.0, 60.0, 1.0) var main_pitch_limit_degrees := 5.0
## 上仰与下俯分开；上仰保持先前试玩确认的 40°。
@export_range(1.0, 80.0, 1.0) var main_elevation_limit_degrees := 40.0
@export_range(10.0, 90.0, 1.0) var sub_yaw_limit_degrees := 60.0
## 顶炮两侧各 180° 即整圈可旋转；不改变左右舷炮的水平射界。
@export_range(10.0, 180.0, 1.0) var dorsal_yaw_limit_degrees := 180.0
@export_range(1.0, 80.0, 1.0) var sub_elevation_limit_degrees := 40.0
@export_range(1.0, 60.0, 1.0) var sub_depression_limit_degrees := 20.0
## 相机在炮座后上方，随水平旋转；保持后移距离较短，减少穿壳。
@export_range(1.0, 8.0, 0.1) var sub_camera_height := 2.0
@export_range(0.0, 5.0, 0.1) var sub_camera_back_distance := 1.3

func _ready() -> void:
	# Blender 的实体预览色未随 GLB 材质导出；按材质名称给白盒临时区分色。
	# 只覆盖当前实例，不改源 GLB；编辑器与运行时使用相同颜色。
	_apply_preview_colors($Ship)
	if Engine.is_editor_hint():
		return
	_setup_live_feeds()
	_build_monitor_menu()
	_build_refit()
	_build_hit_notice()
	_setup_trial_battle()
	for enemy in $Interceptors.get_children():
		# 复制用户场景里的初始敌机配置；模板不会进入场景树。
		_wave_templates.append(enemy.duplicate())
		_connect_trial_enemy(enemy)
	var auto_turrets := AUTO_TURRETS.new()
	auto_turrets.name = "TrialAutoTurrets"
	auto_turrets.trial = self
	add_child(auto_turrets)
	_sync_visual_slots()
	_set_view(0)
	# 旧版自动回归可显式跳过准备阶段；正常启动始终等待玩家开战。
	if OS.is_debug_build() and "--trial-auto-start" in OS.get_cmdline_user_args():
		_start_trial_battle()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	for template in _wave_templates:
		if is_instance_valid(template):
			template.free()

func _connect_trial_enemy(enemy: Node) -> void:
	enemy.target_provider = _find_trial_target
	enemy.damaged.connect(_on_trial_enemy_damaged)
	enemy.attack_requested.connect(_on_enemy_attack_requested)

func _setup_live_feeds() -> void:
	# 每块原始屏幕保留不动：为缺少 UV 的盒体添一个可贴图的独立平面。
	for entry in [["Screen_Port", "FeedPort"], ["Screen_Fore", "FeedRear"], ["Screen_Dorsal", "FeedDorsal"], ["Screen_Starboard", "FeedStarboard"]]:
		var screen := $Ship.find_child(entry[0], true, false) as MeshInstance3D
		var feed := $LiveFeeds.get_node(entry[1]) as SubViewport
		if screen == null or feed == null:
			push_error("监控节点缺失：%s" % entry)
			continue
		# 旧模型的巨大静态字横跨画面；仅在试玩中隐藏，不改源模型。
		var legend := $Ship.find_child(str(entry[0]).replace("Screen_", "Legend_"), true, false) as Node3D
		if legend != null:
			legend.visible = false
		feed.world_3d = get_viewport().world_3d
		_feeds.append(feed)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.52, 0.39)
		var surface := MeshInstance3D.new()
		surface.name = "LiveSurface"
		surface.mesh = quad
		surface.position = Vector3(0, 0.007, 0)
		surface.rotation.x = -PI / 2.0
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = feed.get_texture()
		surface.material_override = material
		screen.add_child(surface)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _notice_time > 0.0:
		_notice_time -= delta
		if _notice_time <= 0.0:
			_hit_notice.text = ""
	_feed_elapsed += delta
	if _feed_elapsed >= 1.0 / monitor_fps:
		_feed_elapsed = fmod(_feed_elapsed, 1.0 / monitor_fps)
		for feed in _feeds:
			feed.render_target_update_mode = SubViewport.UPDATE_ONCE

func _build_hit_notice() -> void:
	_hit_notice = Label.new()
	_hit_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hit_notice.offset_left = -180.0
	_hit_notice.offset_right = 180.0
	_hit_notice.offset_top = 115.0
	_hit_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_notice.add_theme_font_size_override("font_size", 24)
	_hit_notice.add_theme_constant_override("outline_size", 5)
	$Overlay.add_child(_hit_notice)

func _on_trial_enemy_damaged(remaining_hp: float, destroyed: bool, auto_source: String) -> void:
	var actor := "自动炮" if not auto_source.is_empty() else "手动炮"
	if destroyed:
		_destroyed_count += 1
		_hit_notice.text = "%s击毁！  已击落 %d" % [actor, _destroyed_count]
		if _destroyed_count >= _enemy_total:
			_finish_trial_wave()
			return
	else:
		_hit_notice.text = "%s命中！  目标剩余 %.0f" % [actor, remaining_hp]
	_notice_time = 1.5

func _setup_trial_battle() -> void:
	_enemy_total = $Interceptors.get_child_count()
	_turret_health = {"main": trial_main_hp}
	for sector in SECTOR_VIEWS:
		for slot in range(loadout[sector].size()):
			if not (loadout[sector][slot] as String).is_empty():
				_turret_health["%s_%d" % [sector, slot]] = trial_sub_hp
	_battle_status = Label.new()
	_battle_status.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_battle_status.offset_left = -280.0
	_battle_status.offset_right = -15.0
	_battle_status.offset_top = 15.0
	_battle_status.add_theme_font_size_override("font_size", 20)
	_battle_status.add_theme_constant_override("outline_size", 5)
	$Overlay.add_child(_battle_status)
	_battle_result = Label.new()
	_battle_result.set_anchors_preset(Control.PRESET_CENTER)
	_battle_result.offset_left = -260.0
	_battle_result.offset_right = 260.0
	# Keep the recap above the instrument shelf; it is read, not clicked.
	_battle_result.offset_top = -270.0
	_battle_result.offset_bottom = -40.0
	_battle_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_result.add_theme_font_size_override("font_size", 29)
	# Up to seven lost mounts produce six lines; this keeps descenders off the next row.
	_battle_result.add_theme_constant_override("line_spacing", 6)
	_battle_result.add_theme_constant_override("outline_size", 5)
	$Overlay.add_child(_battle_result)
	_update_battle_status()

func _update_battle_status() -> void:
	var text := "炮台耐久（试玩）\n主炮 %.0f" % float(_turret_health.get("main", 0.0))
	for sector in ["port", "starboard", "dorsal"]:
		text += "\n%s：" % SECTOR_NAMES[sector]
		for slot in range(2):
			var key := "%s_%d" % [sector, slot]
			if _turret_health.has(key):
				text += " %d号 %.0f" % [slot + 1, float(_turret_health[key])]
	_battle_status.text = text

func _turret_position(key: String) -> Vector3:
	if key == "main":
		return main_yaw.global_position
	var parts := key.split("_")
	var suffix := "_001" if int(parts[1]) == 1 else ""
	var node := $Ship.find_child(SECTOR_PREFIX[parts[0]] + "_Yaw" + suffix, true, false) as Node3D
	return node.global_position if node != null else Vector3.ZERO

func _find_trial_target(origin: Vector3, preferred := "") -> Dictionary:
	if _battle_state != "active":
		return {}
	if not preferred.is_empty() and float(_turret_health.get(preferred, 0.0)) > 0.0:
		return {"key": preferred, "position": _turret_position(preferred)}
	var target := ""
	var nearest := INF
	for key in _turret_health:
		if float(_turret_health[key]) <= 0.0:
			continue
		var distance: float = origin.distance_squared_to(_turret_position(key))
		if distance < nearest:
			nearest = distance
			target = key
	return {} if target.is_empty() else {"key": target, "position": _turret_position(target)}

func _on_enemy_attack_requested(enemy: Node3D) -> void:
	if _battle_state != "active":
		return
	var target := _find_trial_target(enemy.global_position, enemy._target_key)
	if target.is_empty():
		return
	var muzzle := enemy.find_child("Muzzle", true, false) as Node3D
	if muzzle == null:
		push_error("敌机攻击点缺失")
		return
	var delta: Vector3 = target.position - muzzle.global_position
	var forward := muzzle.global_basis.z.normalized()
	if delta.length_squared() < 0.000001 or delta.length() > enemy.attack_range or forward.dot(delta.normalized()) < cos(deg_to_rad(enemy.fire_cone_degrees)):
		return
	if not _combat_started and _refit.visible:
		_refit.close_refit()
	_combat_started = true
	var shot := ENEMY_PROJECTILE.new()
	shot.target_position = target.position
	shot.direction = forward
	shot.turret_id = target.key
	shot.damage = trial_enemy_damage
	shot.arrived.connect(_apply_enemy_damage)
	$TrialProjectiles.add_child(shot)
	shot.global_position = muzzle.global_position

func _apply_enemy_damage(key: String, amount: float) -> void:
	if _battle_state != "active" or not _turret_health.has(key) or float(_turret_health[key]) <= 0.0:
		return
	_turret_health[key] = maxf(0.0, float(_turret_health[key]) - amount)
	_update_battle_status()
	if float(_turret_health[key]) <= 0.0:
		var turret_name := "主炮"
		if key != "main":
			var parts := key.split("_")
			turret_name = "%s %d 号" % [SECTOR_NAMES[parts[0]], int(parts[1]) + 1]
		_hit_notice.text = "%s 已失守，停止射击" % turret_name
		_notice_time = 1.5
		var current := "main" if _view_index == 0 else "%s_%d" % [_sector, _slot]
		if current == key:
			_main_control = false
			_sub_follow_active = false
			$Overlay/Crosshair.visible = false
			_update_instructions()
		for turret_hp in _turret_health.values():
			if float(turret_hp) > 0.0:
				return
		_end_trial_battle("defeat")

func _end_trial_battle(result: String) -> void:
	if _battle_state != "active":
		return
	_battle_state = result
	_main_control = false
	# 战斗结算后清除在途的双方弹丸，避免已经发出的弹继续伤害或触发反馈。
	for projectile in $TrialProjectiles.get_children():
		projectile.queue_free()
	$Overlay/Crosshair.visible = false
	_update_instructions()
	_battle_result.text = ("战斗胜利" if result == "victory" else "炮台全部失守") + "\n按 R 重新试玩"

func _finish_trial_wave() -> void:
	if _battle_state != "active":
		return
	var finished := _wave_index
	_wave_index += 1
	_battle_state = "preparing"
	_combat_started = false
	for projectile in $TrialProjectiles.get_children():
		projectile.queue_free()
	_sector = ""
	_set_view(0)
	_hit_notice.text = "第 %d 波清空！B 改装，空格开始下一波" % finished
	_notice_time = 5.0

func _apply_preview_colors(node: Node) -> void:
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		if visual.mesh != null:
			for i in range(visual.mesh.get_surface_count()):
				var source := visual.mesh.surface_get_material(i)
				if source == null:
					continue
				var material := StandardMaterial3D.new()
				var label := source.resource_name.to_lower()
				if "screen type" in label:
					material.albedo_color = Color(0.85, 0.9, 0.85)
				elif "screen |" in label:
					material.albedo_color = Color(0.08, 0.7, 0.65)
					material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				elif "moving parts" in label:
					material.albedo_color = Color(0.48, 0.28, 0.16)
				elif "tubes" in label:
					material.albedo_color = Color(0.75, 0.7, 0.57)
				elif "structure" in label:
					material.albedo_color = Color(0.16, 0.2, 0.25)
				elif "lower hull" in label:
					material.albedo_color = Color(0.27, 0.31, 0.36)
				elif "deck" in label:
					material.albedo_color = Color(0.4, 0.46, 0.5)
				elif "cabin" in label:
					material.albedo_color = Color(0.55, 0.54, 0.5)
				else:
					material.albedo_color = Color(0.62, 0.64, 0.65)
				visual.set_surface_override_material(i, material)
	for child in node.get_children():
		_apply_preview_colors(child)

func _set_view(index: int) -> void:
	_view_index = index
	_main_control = false
	_sub_follow_active = false
	$Overlay/Crosshair.visible = false
	var view: Array = VIEWS[index]
	var forward: Vector3 = (view[2] as Vector3).normalized()
	camera.global_position = view[1]
	_yaw = atan2(-forward.x, -forward.z)
	_pitch = asin(clampf(forward.y, -1.0, 1.0))
	_apply_rotation()
	_update_instructions()

func _select_sector(sector: String, slot := -1) -> void:
	if not SECTOR_VIEWS.has(sector):
		return
	var choices: Array = loadout[sector]
	var wanted: int = int(_last_slot[sector]) if slot < 0 else slot
	if wanted < 0 or wanted >= choices.size() or choices[wanted] == "" or float(_turret_health.get("%s_%d" % [sector, wanted], 0.0)) <= 0.0:
		wanted = -1
		for index in range(choices.size()):
			if choices[index] != "" and float(_turret_health.get("%s_%d" % [sector, index], 0.0)) > 0.0:
				wanted = index
				break
	if wanted < 0:
		instructions.text = "%s暂无可用炮台。" % SECTOR_NAMES[sector]
		return
	_sector = sector
	_slot = wanted
	_last_slot[sector] = wanted
	_set_view(SECTOR_VIEWS[sector][wanted])

func _cycle_turret(step: int) -> void:
	if _sector.is_empty() or _view_index == 0 or _view_index == 7:
		return
	var choices: Array = loadout[_sector]
	for offset in range(1, choices.size() + 1):
		var next := posmod(_slot + offset * step, choices.size())
		if choices[next] != "" and float(_turret_health.get("%s_%d" % [_sector, next], 0.0)) > 0.0:
			_select_sector(_sector, next)
			return

func _build_monitor_menu() -> void:
	_monitor_menu = PanelContainer.new()
	_monitor_menu.name = "MonitorSelection"
	_monitor_menu.visible = false
	_monitor_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	$Overlay.add_child(_monitor_menu)

func _build_refit() -> void:
	_refit = REFIT_TRIAL.new()
	_refit.name = "RefitTrial"
	$Overlay.add_child(_refit)
	_refit.closed.connect(_close_refit)
	_refit.loadout_changed.connect(_on_refit_changed)

func _open_refit() -> void:
	# 测试用改装入口：暂停手动瞄准输入、释放鼠标；不伪装成正式战后流程。
	if _combat_started:
		_hit_notice.text = "交战中不能改装；战前按 B 调整"
		_notice_time = 1.5
		return
	_main_control = false
	_sub_follow_active = false
	$Overlay/Crosshair.visible = false
	_set_ui_mode(true)
	_monitor_menu.visible = false
	_hit_notice.text = ""
	_notice_time = 0.0
	_refit.open_refit(loadout)

func _close_refit() -> void:
	_set_ui_mode(false)
	if not _sector.is_empty() and _view_index > 0 and _view_index < 7:
		_select_sector(_sector, _slot)
	else:
		_update_instructions()

func _on_refit_changed(sector: String, index: int, gun_type: String) -> void:
	loadout[sector][index] = gun_type
	var key := "%s_%d" % [sector, index]
	if gun_type.is_empty():
		_turret_health.erase(key)
	elif not _turret_health.has(key):
		_turret_health[key] = trial_sub_hp
	_update_battle_status()
	_sync_visual_slots()

func _sync_visual_slots() -> void:
	# 模型保留全部试摆炮；运行时空槽隐藏对应实例，不更改或移动源文件。
	for sector in SECTOR_BASE_NAMES:
		for index in range(2):
			var node_name: String = SECTOR_BASE_NAMES[sector] + ("_001" if index == 1 else "")
			var base := $Ship.find_child(node_name, true, false) as Node3D
			if base != null:
				base.visible = not (loadout[sector][index] as String).is_empty()

func _set_ui_mode(enabled: bool) -> void:
	_ui_mode = enabled
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if enabled else Input.MOUSE_MODE_CAPTURED
	if not enabled:
		_monitor_menu.visible = false

func _screen_at_pointer(pointer: Vector2) -> String:
	# 对已导入屏面做射线和平面相交；无需修改原模型或添加碰撞体。
	if _view_index != 0:
		return ""
	var origin := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var nearest := INF
	var result := ""
	for entry in [["Screen_Port", "port"], ["Screen_Fore", "rear"], ["Screen_Dorsal", "dorsal"], ["Screen_Starboard", "starboard"]]:
		var screen := $Ship.find_child(entry[0], true, false) as Node3D
		var normal := screen.global_basis.y.normalized()
		var denom := normal.dot(direction)
		if absf(denom) < 0.0001:
			continue
		var distance := normal.dot(screen.global_position - origin) / denom
		if distance <= 0.0 or distance >= nearest:
			continue
		var local := screen.to_local(origin + direction * distance)
		if absf(local.x) <= 0.26 and absf(local.z) <= 0.195:
			nearest = distance
			result = entry[1]
	return result

func _show_monitor_menu(sector: String, pointer: Vector2) -> void:
	for child in _monitor_menu.get_children():
		child.queue_free()
	var column := VBoxContainer.new()
	_monitor_menu.add_child(column)
	var heading := Label.new()
	heading.text = "%s炮位：点击切换（不自动接管）" % SECTOR_NAMES[sector]
	column.add_child(heading)
	for i in range(loadout[sector].size()):
		var label: String = loadout[sector][i]
		var button := Button.new()
		button.name = "Slot%d" % i
		button.text = "%d号 · %s" % [i + 1, label if not label.is_empty() else "空槽（改装中安装）"]
		button.disabled = label.is_empty() or float(_turret_health.get("%s_%d" % [sector, i], 0.0)) <= 0.0
		button.pressed.connect(_choose_monitor_turret.bind(sector, i))
		column.add_child(button)
	_monitor_menu.position = Vector2(clampf(pointer.x, 0.0, get_viewport().get_visible_rect().size.x - 300.0), clampf(pointer.y, 0.0, get_viewport().get_visible_rect().size.y - 160.0))
	_monitor_menu.visible = true

func _choose_monitor_turret(sector: String, slot: int) -> void:
	_select_sector(sector, slot)
	_set_ui_mode(false)

func _update_instructions() -> void:
	var state := "主炮接管中：鼠标瞄准，左键发射，右键退出" if _main_control else "舰桥按右键接管主炮（可击落测试敌机）"
	if _view_index == 0 and float(_turret_health.get("main", 0.0)) <= 0.0:
		state = "主炮已失守，切换到其他炮位"
	if _view_index > 0 and _view_index < 7 and not _sector.is_empty():
		var mode := "接管中：鼠标瞄准，左键射击，右键退出" if _main_control else "右键接管；Q 上一门 / E 下一门"
		if _battle_state == "active" and float(_turret_health.get("%s_%d" % [_sector, _slot], 0.0)) <= 0.0:
			mode = "炮位不可用，仅观察；1 回舰桥，或切换其他炮位"
		state = "%s %d号 · %s　%s" % [SECTOR_NAMES[_sector], _slot + 1, loadout[_sector][_slot], mode]
	var phase := "第 %d 波准备：B 改装，空格开战" % _wave_index
	if _battle_state == "active":
		phase = "战斗中：改装已锁定"
	elif _battle_state != "preparing":
		phase = "战斗结束：R 重新试玩"
	instructions.text = "视角：%s    1 舰桥  2 左  3 右  4 上  5 后\n%s；中键显示鼠标。\n%s。四屏：左 / 后 / 上 / 右；接管时该炮转手动。" % [VIEWS[_view_index][0], state, phase]

func _start_trial_battle() -> void:
	if _battle_state != "preparing" or (_refit != null and _refit.visible):
		return
	if _wave_index > 1:
		# 直到玩家确认才重生敌机并让当前已安装炮台满耐久进战。
		for enemy in $Interceptors.get_children():
			$Interceptors.remove_child(enemy)
			enemy.queue_free()
		for template in _wave_templates:
			var enemy := template.duplicate()
			_connect_trial_enemy(enemy)
			$Interceptors.add_child(enemy)
		for key in _turret_health:
			_turret_health[key] = trial_main_hp if key == "main" else trial_sub_hp
		_destroyed_count = 0
		_update_battle_status()
		$TrialAutoTurrets.cooldowns.clear()
	_battle_state = "active"
	_combat_started = true
	_hit_notice.text = "第 %d 波开始" % _wave_index
	_notice_time = 1.5
	_update_instructions()

func _aim_main_gun(yaw: float, pitch: float) -> void:
	# 旋转导入关节：yaw 本地 Y、pitch 本地 X；不移动或重建炮座。
	main_yaw.rotation.y = clampf(yaw, -deg_to_rad(main_yaw_limit_degrees), deg_to_rad(main_yaw_limit_degrees))
	main_pitch.rotation.x = clampf(pitch, -deg_to_rad(main_pitch_limit_degrees), deg_to_rad(main_elevation_limit_degrees))

func _sub_joint(kind: String) -> Node3D:
	var suffix := "_001" if _slot == 1 else ""
	return $Ship.find_child(SECTOR_PREFIX[_sector] + "_" + kind + suffix, true, false) as Node3D

func _clamp_sub_aim() -> void:
	var reference: Vector3 = VIEWS[SECTOR_VIEWS[_sector][_slot]][2]
	var center := atan2(-reference.x, -reference.z)
	var delta := wrapf(_yaw - center, -PI, PI)
	var yaw_limit := dorsal_yaw_limit_degrees if _sector == "dorsal" else sub_yaw_limit_degrees
	_yaw = center + clampf(delta, -deg_to_rad(yaw_limit), deg_to_rad(yaw_limit))
	_pitch = clampf(_pitch, -deg_to_rad(sub_depression_limit_degrees), deg_to_rad(sub_elevation_limit_degrees))

func _aim_sub_gun() -> void:
	var yaw_node := _sub_joint("Yaw")
	var pitch_node := _sub_joint("Pitch")
	if yaw_node == null or pitch_node == null:
		push_error("副炮关节缺失：%s %d" % [_sector, _slot])
		return
	yaw_node.rotation.y = _yaw
	pitch_node.rotation.x = _pitch
	# 仅随水平角绕炮座后移；不随俯仰绕长臂，减少镜头穿入船体。
	if _sub_follow_active:
		var backward := Vector3(sin(_yaw), 0.0, cos(_yaw))
		camera.global_position = pitch_node.global_position + Vector3.UP * sub_camera_height + backward * sub_camera_back_distance

func _fire_sub_gun() -> Node3D:
	var muzzle := _sub_joint("Muzzle")
	if muzzle == null:
		push_error("副炮炮口缺失：%s %d" % [_sector, _slot])
		return null
	var shot := TRIAL_PROJECTILE.new()
	shot.direction = muzzle.global_basis.y.normalized()
	$TrialProjectiles.add_child(shot)
	shot.global_position = muzzle.global_position
	return shot

func _standard_speed_multiplier() -> float:
	return 1.0

func _standard_auto_interval() -> float:
	return trial_auto_interval

func _fire_main_gun() -> Node3D:
	# 子弹使用当前炮口的世界坐标与局部 +Y 方向，不使用模型导出时的静态坐标。
	var shot := TRIAL_PROJECTILE.new()
	shot.scale_speed_at_fixed_range(_standard_speed_multiplier())
	shot.direction = main_muzzle.global_basis.y.normalized()
	$TrialProjectiles.add_child(shot)
	shot.global_position = main_muzzle.global_position
	return shot

func _apply_rotation() -> void:
	camera.rotation = Vector3(_pitch, _yaw, 0.0)

func _input(event: InputEvent) -> void:
	if _battle_state != "active" and _battle_state != "preparing":
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			get_tree().reload_current_scene()
		return
	if _refit != null and _refit.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_refit.close_refit()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE and _battle_state == "preparing":
			_start_trial_battle()
		elif event.keycode == KEY_ESCAPE:
			_set_ui_mode(not _ui_mode)
		elif event.keycode == KEY_B:
			_open_refit()
		elif _ui_mode:
			return
		elif event.keycode == KEY_1:
			_sector = ""
			_set_view(0)
		elif event.keycode == KEY_2:
			_select_sector("port")
		elif event.keycode == KEY_3:
			_select_sector("starboard")
		elif event.keycode == KEY_4:
			_select_sector("dorsal")
		elif event.keycode == KEY_5:
			_sector = ""
			_set_view(7)
		elif event.keycode == KEY_Q:
			_cycle_turret(-1)
		elif event.keycode == KEY_E:
			_cycle_turret(1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_set_ui_mode(not _ui_mode)
		elif _ui_mode:
			if event.button_index == MOUSE_BUTTON_LEFT and not (_monitor_menu.visible and _monitor_menu.get_global_rect().has_point(event.position)):
				var target := _screen_at_pointer(event.position)
				if target == "rear":
					_sector = ""
					_set_view(7)
					_set_ui_mode(false)
				elif not target.is_empty():
					_show_monitor_menu(target, event.position)
				else:
					_monitor_menu.visible = false
			return
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.button_index == MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_RIGHT and _view_index != 7:
			var turret_key := "main" if _view_index == 0 else "%s_%d" % [_sector, _slot]
			if float(_turret_health.get(turret_key, 0.0)) <= 0.0:
				return
			_main_control = not _main_control
			$Overlay/Crosshair.visible = _main_control
			if _main_control:
				if _view_index == 0:
					_yaw = clampf(_yaw, -deg_to_rad(main_yaw_limit_degrees), deg_to_rad(main_yaw_limit_degrees))
					_pitch = clampf(_pitch, -deg_to_rad(main_pitch_limit_degrees), deg_to_rad(main_elevation_limit_degrees))
					_aim_main_gun(_yaw, _pitch)
				else:
					_clamp_sub_aim()
					_sub_follow_active = false
					_aim_sub_gun()
					_sub_follow_active = true
					_aim_sub_gun()
				_apply_rotation()
			else:
				_sub_follow_active = false
			_update_instructions()
		elif event.button_index == MOUSE_BUTTON_LEFT and _main_control and _battle_state == "active":
			if _view_index == 0:
				_fire_main_gun()
			else:
				_fire_sub_gun()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-85.0), deg_to_rad(85.0))
		if _main_control:
			if _view_index == 0:
				_yaw = clampf(_yaw, -deg_to_rad(main_yaw_limit_degrees), deg_to_rad(main_yaw_limit_degrees))
				_pitch = clampf(_pitch, -deg_to_rad(main_pitch_limit_degrees), deg_to_rad(main_elevation_limit_degrees))
			else:
				_clamp_sub_aim()
		_apply_rotation()
		if _main_control:
			if _view_index == 0:
				_aim_main_gun(_yaw, _pitch)
			else:
				_aim_sub_gun()
