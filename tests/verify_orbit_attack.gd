extends SceneTree
## 受控推进整条轨迹，验证每个起点确实绕飞、攻击、脱离并回到绕飞。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var nodes := scene.get_node("Interceptors").get_children()
	for enemy in nodes:
		enemy.set_physics_process(false)
	var failures := 0
	for enemy in nodes:
		var visits := 0
		var bursts := 0
		var shots := 0
		var invalid := 0
		var angular_travel := 0.0
		var last := ""
		for i in range(1600):
			var before: Vector3 = enemy.global_position
			var phase_before: String = enemy.phase
			var n: int = scene.get_node("TrialProjectiles").get_child_count()
			enemy.advance(0.05)
			var phase: String = enemy.phase
			if phase == "orbit" and last != "orbit":
				visits += 1
			if phase == "burst" and last != "burst":
				bursts += 1
			if phase_before == "orbit" and phase == "orbit":
				var a: Vector3 = before - enemy.ship_center
				var b: Vector3 = enemy.global_position - enemy.ship_center
				a.y = 0.0
				b.y = 0.0
				if a.length_squared() > 0.001 and b.length_squared() > 0.001:
					angular_travel += a.angle_to(b)
			var diff: Vector3 = enemy.global_position - before
			if diff.length_squared() > 0.0001 and diff.normalized().dot(enemy.visual.global_basis.z.normalized()) < 0.999:
				invalid += 1
			var total: int = scene.get_node("TrialProjectiles").get_child_count()
			if total > n:
				shots += total - n
				var shot: Node3D = scene.get_node("TrialProjectiles").get_child(total - 1)
				var muzzle: Node3D = enemy.visual.find_child("Muzzle", true, false)
				var direction: Vector3 = shot.direction
				if phase_before != "burst" or direction.dot(muzzle.global_basis.z.normalized()) < 0.999 or direction.dot((shot.target_position - shot.global_position).normalized()) < cos(deg_to_rad(enemy.fire_cone_degrees)) - 0.0001:
					invalid += 1
			last = phase
		var ok := visits >= 2 and bursts >= 1 and shots >= 1 and angular_travel > 0.3 and invalid == 0
		print("ORBIT ",enemy.name," visits=",visits," bursts=",bursts," shots=",shots," angular=",angular_travel," invalid=",invalid," state=",enemy.phase," OK=",ok)
		if not ok:
			failures += 1
	print("ORBIT_ATTACK_FAILURES=",failures)
	scene.queue_free()
	quit(failures)
