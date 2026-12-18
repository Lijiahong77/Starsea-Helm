extends SceneTree
## 受控扣血用于验证失守炮台禁用及战斗结束后的状态锁定。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	scene._apply_enemy_damage("main", 9999.0)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var main_blocked: bool = not scene._main_control and scene._battle_state == "active"
	scene._select_sector("port", 0)
	scene._input(right)
	var port_works: bool = scene._main_control
	scene._apply_enemy_damage("port_0", 9999.0)
	var port_disengaged: bool = not scene._main_control
	scene._input(right)
	var port_blocked: bool = not scene._main_control
	scene._apply_enemy_damage("starboard_0", 9999.0)
	scene._apply_enemy_damage("dorsal_0", 9999.0)
	var defeated: bool = scene._battle_state == "defeat"
	var snapshot: Dictionary = scene._turret_health.duplicate()
	scene._apply_enemy_damage("main", 9999.0)
	var locked: bool = scene._turret_health == snapshot
	var ok := main_blocked and port_works and port_disengaged and port_blocked and defeated and locked
	print("MAIN_BLOCKED=",main_blocked," SURVIVING_PORT_WORKS=",port_works," LOST_PORT_RELEASED=",port_disengaged," LOST_PORT_BLOCKED=",port_blocked," DEFEAT=",defeated," END_LOCKED=",locked)
	print("TURRET_LOSS_FAILURES=", 0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
