extends SceneTree
## 真正开火路径：唯一存活主炮接管期间不自动射击，退出后对固定目标自动命中。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	var enemies := scene.get_node("Interceptors").get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(1000, 1000, 1000)
	for key in ["port_0", "starboard_0", "dorsal_0"]:
		scene._turret_health[key] = 0.0
	var target: Node3D = enemies[0]
	target.global_position = scene.main_muzzle.global_position + scene.main_muzzle.global_basis.y.normalized() * 30
	var before: float = target.hp
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	await create_timer(2.7).timeout
	var manual_silent: bool = is_instance_valid(target) and target.hp == before
	scene._input(right)
	await create_timer(3.2).timeout
	var auto_hit: bool = is_instance_valid(target) and target.hp < before
	print("MANUAL_SUSPENDS_OWN_AUTO=",manual_silent," RELEASE_RESUMES_AND_HITS=",auto_hit," hp=",target.hp if is_instance_valid(target) else -1)
	var ok := manual_silent and auto_hit
	print("AUTO_TAKEOVER_FAILURES=", 0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
