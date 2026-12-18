extends SceneTree
## CPU sightline check of the actual cameras and loaded hull triangles; not a screenshot.
const CUES = preload("res://features/voyage/station_cues.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var cues: Node3D
	for child in scene.get_children():
		if child.get_script() == CUES:
			cues = child
	if not cues:
		cues = CUES.new()
		scene.add_child(cues)
	cues.call("set_phase", "docked", 1)
	var berth: Node3D = cues.get_node("Berth")
	var blockers := []
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh or not mesh.is_visible_in_tree() or cues.is_ancestor_of(mesh):
			continue
		var faces := mesh.mesh.generate_triangle_mesh()
		if faces:
			blockers.append([mesh, mesh.global_transform.affine_inverse(), faces])
	var cameras := {"Bridge": scene.get_node("PlayerCamera")}
	for viewport in scene.get_node("LiveFeeds").get_children():
		cameras[viewport.name] = viewport.get_camera_3d()
	var failures := 0
	for key in cameras:
		var cam: Camera3D = cameras[key]
		var rect := cam.get_viewport().get_visible_rect()
		var clear := 0
		for piece in berth.get_children():
			var point: Vector3 = piece.global_position
			if cam.is_position_behind(point) or not rect.has_point(cam.unproject_position(point)):
				continue
			var blocked := false
			for obj in blockers:
				if not cam.cull_mask & obj[0].layers:
					continue
				var inverse: Transform3D = obj[1]
				var hit: Dictionary = obj[2].intersect_segment(inverse * cam.global_position, inverse * point)
				if not hit.is_empty():
					blocked = true
					break
			if not blocked:
				clear += 1
		var projected := cam.unproject_position(berth.global_position) / rect.size
		var expected_clear: bool = key in ["Bridge", "FeedDorsal", "FeedPort"]
		if (clear > 0) != expected_clear or (key == "Bridge" and (absf(projected.x - 0.5) < 0.12 or clear < 8)):
			failures += 1
		print("STATION_SIGHT ", key, " clear=", clear, "/", berth.get_child_count(), " projected_norm=", projected)
	scene.free()
	print("STATION_SIGHT failures=", failures)
	quit(failures)
