extends SceneTree
## 在场景的真实 AI 上按小步推进一个以上攻击循环，观察状态及每次开火射界。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var failures := 0
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	for enemy in scene.get_node("Interceptors").get_children():
		var phases := {}
		var bursts := 0
		var emitted := 0
		var invalid := 0
		var last := ""
		for i in range(600):
			var old_pos: Vector3 = enemy.global_position
			var shot_count: int = scene.get_node("TrialProjectiles").get_child_count()
			enemy.advance(0.05)
			var phase: String = enemy.phase
			phases[phase] = true
			if phase == "burst" and last != "burst":
				bursts += 1
			var move: Vector3 = enemy.global_position - old_pos
			if move.length_squared() > 0.00001 and move.normalized().dot(enemy.visual.global_basis.z.normalized()) < 0.999:
				invalid += 1
			var after: int = scene.get_node("TrialProjectiles").get_child_count()
			if after > shot_count:
				emitted += after - shot_count
				var shot: Node3D = scene.get_node("TrialProjectiles").get_child(after - 1)
				var muzzle: Node3D = enemy.visual.find_child("Muzzle", true, false)
				var direction: Vector3 = shot.direction
				var target_direction: Vector3 = (shot.target_position - shot.global_position).normalized()
				if direction.dot(muzzle.global_basis.z.normalized()) < 0.999 or direction.dot(target_direction) < cos(deg_to_rad(enemy.fire_cone_degrees)) - 0.0001 or last == "retreat":
					invalid += 1
			last = phase
		var ok := phases.has("approach") and phases.has("aim") and phases.has("burst") and phases.has("retreat") and bursts >= 2 and emitted >= 2 and invalid == 0
		print(enemy.name, " phases=", phases.keys(), " bursts=", bursts, " shots=", emitted, " invalid=", invalid, " position=", enemy.global_position, " state=", enemy.phase, " target=", scene._find_trial_target(enemy.global_position), " ok=", ok)
		if not ok:
			failures += 1
	print("ATTACK_CYCLE_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
