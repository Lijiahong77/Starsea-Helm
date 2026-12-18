extends SceneTree
## 后方观察点只选存活炮台；销毁目标后重新选炮台，不新增后方实体。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	var origin := Vector3(0, 6, 100)
	var first: Dictionary = scene._find_trial_target(origin)
	var valid_first: bool = not first.is_empty() and scene._turret_health.has(first.key) and float(scene._turret_health[first.key]) > 0.0
	if not valid_first:
		print("FAIL missing valid turret target")
		scene.queue_free()
		quit(1)
		return
	scene._apply_enemy_damage(first.key, 10000.0)
	var next: Dictionary = scene._find_trial_target(origin, first.key)
	var retarget: bool = not next.is_empty() and next.key != first.key and scene._turret_health.has(next.key) and float(scene._turret_health[next.key]) > 0.0
	var rear_entity_absent: bool = not scene._turret_health.has("rear") and not scene._turret_health.has("aft")
	var ok := retarget and rear_entity_absent
	print("BEHIND_TARGET_FIRST=",first.key," NEXT=",next.get("key","")," REACQUIRE=",retarget," NO_REAR_TARGET=",rear_entity_absent)
	print("ENEMY_TURRET_TARGET_FAILURES=", 0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
