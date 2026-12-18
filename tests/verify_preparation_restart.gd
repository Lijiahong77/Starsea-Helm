extends SceneTree
## 实际切换主场景，胜负后 R 重开必须重新等待玩家，而非自动进入战斗。
func _initialize() -> void:
	_run.call_deferred()
func press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event
func _run() -> void:
	change_scene_to_file("res://scenes/whitebox_view.tscn")
	await process_frame
	await process_frame
	var scene: Node3D = current_scene
	scene._input(press(KEY_SPACE))
	var started: bool = scene._battle_state == "active"
	scene._end_trial_battle("defeat")
	scene._input(press(KEY_R))
	await process_frame
	await process_frame
	var fresh: Node3D = current_scene
	var enemy: Node3D = fresh.get_node("Interceptors/FrontInterceptor")
	var pos := enemy.global_position
	await create_timer(2.2).timeout
	var resets: bool = fresh != scene and fresh._battle_state == "preparing" and enemy.global_position.distance_to(pos) < 0.001 and fresh.get_node("TrialProjectiles").get_child_count() == 0
	print("STARTED=",started," RESTART_WAITS=",resets)
	print("PREP_RESTART_FAILURES=",0 if started and resets else 1)
	quit(0 if started and resets else 1)
