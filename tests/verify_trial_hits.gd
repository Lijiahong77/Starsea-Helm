extends SceneTree
## 图形测试：固定目标以隔离瞄准，从真实主炮输入发射；不是完整移动战斗体验。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var enemy: Node3D = scene.get_node("Interceptors/FrontInterceptor")
	enemy.set_physics_process(false)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	scene._input(right)
	var muzzle: Node3D = scene.main_muzzle
	var direction := muzzle.global_basis.y.normalized()
	enemy.global_position = muzzle.global_position + direction * 20.0
	var health = enemy.get("hp")
	if health == null:
		print("FAIL: interceptor has no health; projectile cannot damage it")
		scene.queue_free()
		quit(1)
		return
	var before: float = health
	if absf(before - 50.0) > 0.01:
		print("FAIL expected 50 initial hp, got ", before)
		scene.queue_free()
		quit(1)
		return
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	var failures := 0
	for hit in range(1, 6):
		scene._input(left)
		await create_timer(0.4).timeout
		var alive := is_instance_valid(enemy)
		var ok := false
		if hit < 5:
			ok = alive and absf(float(enemy.get("hp")) - (before - hit * 10.0)) < 0.01
		else:
			ok = not alive
		print("HIT ", hit, " ALIVE=", alive, " OK=", ok)
		if not ok:
			failures += 1
			if not alive:
				break
	print("TRIAL_HIT_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
