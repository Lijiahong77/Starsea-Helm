extends SceneTree
## 固定目标：验证范围、360°顶炮、接管互斥、其他炮并行及失守／结算静默。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	var auto := scene.get_node("TrialAutoTurrets")
	auto.set_physics_process(false)
	var enemies := scene.get_node("Interceptors").get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	var target: Node3D = enemies[0]
	var top: Node3D = auto._joints("dorsal_0")[2]
	target.global_position = top.global_position + Vector3(0, 3, 40)
	var top_back: bool = auto._select_target("dorsal_0") == target
	var main_back_blocked: bool = auto._select_target("main") == null
	target.global_position = top.global_position + Vector3(0, 0, 500)
	var range_blocked: bool = auto._select_target("dorsal_0") == null
	target.global_position = top.global_position + Vector3(0, 3, 40)
	target.hp = 0.0
	var dead_blocked: bool = auto._select_target("dorsal_0") == null
	target.hp = target.max_hp
	target.global_position = scene.main_muzzle.global_position + Vector3(0, 8, -55)
	var main_eligible: bool = auto._select_target("main") == target
	var top_eligible: bool = auto._select_target("dorsal_0") == target
	for key in ["port_0", "starboard_0"]:
		scene._turret_health[key] = 0.0
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var shots := scene.get_node("TrialProjectiles")
	var before: int = shots.get_child_count()
	auto._physics_process(2.1)
	var all: Array = shots.get_children()
	var other_fires: bool = all.size() == before + 1 and all.back().auto_source == "dorsal_0"
	var spawned: Node3D = all.back() if other_fires else null
	var muzzle: Node3D = auto._joints("dorsal_0")[2]
	var origin_ok: bool = spawned != null and spawned.global_position.distance_to(muzzle.global_position) < 0.001 and (spawned.direction as Vector3).dot(muzzle.global_basis.y.normalized()) > 0.999
	scene._turret_health["dorsal_0"] = 0.0
	auto.cooldowns.clear()
	var count: int = shots.get_child_count()
	auto._physics_process(2.1)
	var lost_silent: bool = shots.get_child_count() == count
	scene._battle_state = "defeat"
	scene._turret_health["dorsal_0"] = 80.0
	auto.cooldowns.clear()
	auto._physics_process(2.1)
	var end_silent: bool = shots.get_child_count() == count
	scene._battle_state = "active"
	scene._refit.open_refit(scene.loadout)
	auto.cooldowns.clear()
	auto._physics_process(2.1)
	var refit_silent: bool = shots.get_child_count() == count
	var ok := top_back and main_back_blocked and range_blocked and dead_blocked and main_eligible and top_eligible and other_fires and origin_ok and lost_silent and end_silent and refit_silent
	print("TOP_REAR=",top_back," MAIN_REAR_BLOCKED=",main_back_blocked," RANGE_BLOCKED=",range_blocked," DEAD_BLOCKED=",dead_blocked," BOTH_ELIGIBLE=",main_eligible and top_eligible," OTHER_AUTO=",other_fires," MUZZLE=",origin_ok," DESTROYED_SILENT=",lost_silent," END_SILENT=",end_silent," REFIT_SILENT=",refit_silent)
	print("AUTO_RULE_FAILURES=",0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
