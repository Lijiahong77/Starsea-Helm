extends SceneTree
## 真实炮口发出手动与自动弹，立即结束战斗，检查飞行中的弹不能再造成伤害。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	var target: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	target.global_position = scene.main_muzzle.global_position + scene.main_muzzle.global_basis.y.normalized() * 30
	var before: float = target.hp
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	scene._input(left)
	var fired_auto: bool = scene.get_node("TrialAutoTurrets")._fire_at("main", target)
	scene._end_trial_battle("defeat")
	await create_timer(0.7).timeout
	var unchanged: bool = is_instance_valid(target) and target.hp == before
	print("AUTO_SPAWNED=",fired_auto," NO_POST_RESULT_DAMAGE=",unchanged," hp=",target.hp if is_instance_valid(target) else -1)
	print("POST_RESULT_FAILURES=",0 if fired_auto and unchanged else 1)
	scene.queue_free()
	quit(0 if fired_auto and unchanged else 1)
