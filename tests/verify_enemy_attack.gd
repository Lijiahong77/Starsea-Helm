extends SceneTree
## 图形测试：让一架正常接近并进入攻击距离，观察敌方弹丸和炮台真实扣血。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var health = scene.get("_turret_health")
	if health == null:
		print("FAIL: no turret durability or enemy attack exists")
		scene.queue_free()
		quit(1)
		return
	var before: Dictionary = health.duplicate()
	# 新行为先绕飞一段时间再寻找进攻机会。
	await create_timer(14.0).timeout
	var after: Dictionary = scene.get("_turret_health")
	var damaged := false
	for key in before:
		if float(after[key]) < float(before[key]):
			damaged = true
	print("NORMAL_ENEMY_ATTACK_DAMAGES_TURRET=", damaged)
	print("ENEMY_ATTACK_FAILURES=", 0 if damaged else 1)
	scene.queue_free()
	quit(0 if damaged else 1)
