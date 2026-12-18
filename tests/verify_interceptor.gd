extends SceneTree
## 真实场景三架敌机：导出炮口、初始接近、机头与炮口方向。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var group := scene.get_node_or_null("Interceptors")
	if group == null:
		print("FAIL: scene has no editable interceptor instances")
		scene.queue_free()
		quit(1)
		return
	var failures := 0
	for name in ["FrontInterceptor", "PortInterceptor", "UpperInterceptor"]:
		var rig := group.get_node_or_null(name) as Node3D
		if rig == null or not rig.has_method("advance"):
			print("FAIL: missing flight rig ", name)
			failures += 1
			continue
		var visual := rig.get_node_or_null("Interceptor") as Node3D
		var muzzle := visual.find_child("Muzzle", true, false) as Node3D if visual != null else null
		var local_muzzle: Vector3 = visual.to_local(muzzle.global_position) if muzzle != null else Vector3.INF
		var muzzle_ok: bool = muzzle != null and local_muzzle.distance_to(Vector3(0, -0.840, 0.525)) < 0.01
		var target: Dictionary = scene._find_trial_target(rig.global_position)
		var start_dist: float = rig.global_position.distance_to(target.position)
		var before: Vector3 = rig.global_position
		rig.advance(0.1)
		var approaching: bool = rig.global_position.distance_to(target.position) < start_dist
		var heading: Vector3 = (rig.global_position - before).normalized()
		var nose_follows_velocity: bool = visual.global_basis.z.normalized().dot(heading) > 0.999
		var muzzle_follows_nose: bool = muzzle != null and muzzle.global_basis.z.normalized().dot(visual.global_basis.z.normalized()) > 0.999
		print(name, " muzzle=", muzzle_ok, " approaching=", approaching, " nose_velocity=", nose_follows_velocity, " muzzle_nose=", muzzle_follows_nose)
		if not muzzle_ok or not approaching or not nose_follows_velocity or not muzzle_follows_nose:
			failures += 1
	print("INTERCEPTOR_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
