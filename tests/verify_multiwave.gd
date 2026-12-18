extends SceneTree
## 多波受控损伤复现；第二波实际飞行，清波计数独立，第三波不自动启动。
func _initialize() -> void:
	_run.call_deferred()
func _start(scene: Node) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	scene._input(e)
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.trial_auto_enabled = false
	_start(scene)
	for e in scene.get_node("Interceptors").get_children():
		e.take_trial_damage(1000.0)
	await process_frame
	await process_frame
	_start(scene)
	var list := scene.get_node("Interceptors").get_children()
	var enemy: Node3D = list[0]
	var initial := enemy.global_position
	await create_timer(0.35).timeout
	var moves: bool = enemy.global_position.distance_to(initial) > 0.1
	enemy.take_trial_damage(1000.0)
	var single: bool = scene._destroyed_count == 1 and scene._battle_state == "active"
	list[1].take_trial_damage(1000.0)
	list[2].take_trial_damage(1000.0)
	await process_frame
	await process_frame
	var waits: bool = scene._wave_index == 3 and scene._battle_state == "preparing" and scene.get_node("Interceptors").get_child_count() == 0
	_start(scene)
	var third: bool = scene._battle_state == "active" and scene._wave_index == 3 and scene.get_node("Interceptors").get_child_count() == 3 and scene._destroyed_count == 0
	print("SECOND_MOVES=",moves," SECOND_FIRST_KILL=",single," THIRD_WAITS=",waits," THIRD_STARTS=",third)
	print("MULTIWAVE_FAILURES=",0 if moves and single and waits and third else 1)
	scene.queue_free()
	quit(0 if moves and single and waits and third else 1)
