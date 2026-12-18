extends SceneTree
## 通过真实键鼠输入验证：准备阶段可改装但不交战，退出改装后空格才开战。
func _initialize() -> void:
	_run.call_deferred()
func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event
func mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var enemy: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	var start_pos := enemy.global_position
	await create_timer(2.3).timeout
	var ready_safe: bool = enemy.global_position.distance_to(start_pos) < 0.001 and scene.get_node("TrialProjectiles").get_child_count() == 0
	scene._input(mouse(MOUSE_BUTTON_RIGHT))
	scene._input(mouse(MOUSE_BUTTON_LEFT))
	var manual_blocked: bool = scene.get_node("TrialProjectiles").get_child_count() == 0
	scene._input(key(KEY_B))
	var refit_open: bool = scene._refit.visible
	scene._input(key(KEY_SPACE))
	await create_timer(0.25).timeout
	var refit_safe: bool = scene._refit.visible and enemy.global_position.distance_to(start_pos) < 0.001
	scene._input(key(KEY_ESCAPE))
	scene._input(key(KEY_SPACE))
	await create_timer(0.4).timeout
	var begins: bool = scene._battle_state == "active" and enemy.global_position.distance_to(start_pos) > 0.1
	scene._input(key(KEY_B))
	var combat_locked: bool = not scene._refit.visible
	var ok := ready_safe and manual_blocked and refit_open and refit_safe and begins and combat_locked
	print("PREP_SAFE=",ready_safe," MANUAL_BLOCKED=",manual_blocked," REFIT_OPEN=",refit_open," REFIT_SAFE=",refit_safe," START_MOVES=",begins," COMBAT_LOCKED=",combat_locked)
	print("PREP_FAILURES=",0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
