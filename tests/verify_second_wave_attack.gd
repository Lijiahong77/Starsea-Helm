extends SceneTree
## 先受控清空第一波；第二波不固定敌人，观察其正常飞行和攻击造成炮台损伤。
func _initialize() -> void:
	_run.call_deferred()
func press_space(scene: Node) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	scene._input(e)
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.trial_auto_enabled = false
	press_space(scene)
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.take_trial_damage(1000.0)
	await process_frame
	await process_frame
	press_space(scene)
	var damaged := false
	for i in range(30):
		await create_timer(1.0).timeout
		for key in scene._turret_health:
			var max_hp: float = scene.trial_main_hp if key == "main" else scene.trial_sub_hp
			if float(scene._turret_health[key]) < max_hp:
				damaged = true
		if damaged:
			break
	print("SECOND_WAVE_NATURAL_ATTACK_DAMAGE=",damaged," HP=",scene._turret_health)
	print("SECOND_WAVE_ATTACK_FAILURES=",0 if damaged else 1)
	scene.queue_free()
	quit(0 if damaged else 1)
