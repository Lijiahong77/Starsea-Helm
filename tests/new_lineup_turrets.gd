extends SceneTree
const ADAPTER = preload("res://features/turrets/turret_adapter.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", text)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var packed := load("res://scenes/whitebox_view.tscn") as PackedScene
	check(packed != null, "scene loaded")
	if packed == null:
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	var ship: Node = scene.get_node("Ship")
	var n := 0
	var adapters: Array = []
	for sector in ["port", "starboard", "dorsal"]:
		for slot in range(2):
			var a = ADAPTER.new()
			check(a.bind_slot(ship, sector, slot), "bind %s %d" % [sector, slot])
			adapters.append(a)
			for id in ADAPTER.IDS:
				check(a.install(id), "install %s %s %d" % [id, sector, slot])
				if a.model == null:
					continue
				var count: int = 3 if id in ["rapid", "spread"] else (2 if id == "anti_air" else 1)
				check(a.muzzles.size() == count, "muzzle count " + id)
				for angles in [[0.0, 0.0], [1.2, 0.3], [-2.1, -0.25]]:
					a.original_yaw.rotation.y = angles[0]
					a.original_pitch.rotation.x = angles[1]
					a.sync_joints()
					var expected: Vector3 = (a.original_base.global_basis * Basis(Vector3.UP, angles[0]) * Basis(Vector3.RIGHT, angles[1]) * Vector3.FORWARD).normalized()
					for i in range(count):
						var pose: Dictionary = a.muzzle_pose(i)
						check(pose.direction.dot(expected) > 0.9999, "world direction %s %s %d %s" % [id, sector, slot, angles])
						check(pose.position.distance_to(a.muzzles[i].global_position) < 0.00001 and pose.node == a.muzzles[i], "source marker " + id)
				check(a.muzzle_pose(-1).is_empty() and a.muzzle_pose(count).is_empty(), "explicit index " + id)
				scene._sector = sector
				scene._slot = slot
				for index in range(count):
					var selected: Dictionary = a.muzzle_pose(index)
					check(a.sync_legacy_muzzle(index), "legacy bridge " + id)
					var shot: Node3D = scene._fire_sub_gun()
					check(shot != null and shot.global_position.distance_to(selected.position) < 0.0001 and shot.direction.dot(selected.direction) > 0.9999, "real manual shot " + id)
					if shot != null:
						shot.queue_free()
				n += 1
			var old: Node3D = a.model
			check(not a.install("unknown") and a.model == old, "failed replacement preserves model")
			a.uninstall()
			check(a.model == null and a.muzzles.is_empty(), "uninstall")
	for a in adapters:
		a.queue_free()
	print("NEW_LINEUP_TURRETS: slots=6 models=8 replacements=", n, " failures=", failures)
	scene.queue_free()
	quit(failures)
