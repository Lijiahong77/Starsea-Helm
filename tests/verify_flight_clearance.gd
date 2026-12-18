extends SceneTree
## 受控 60 秒：敌机中心路径线段对每个可见船体网格的世界包围盒扩张 4.5m 做保守检查。
## 包围盒并非真实网格碰撞；包含所有船体零件会高估相交。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var boxes: Array = []
	for mesh_node in scene.get_node("Ship").find_children("*", "MeshInstance3D", true, false):
		var item := mesh_node as MeshInstance3D
		if item.mesh != null and item.is_visible_in_tree():
			var box: AABB = item.global_transform * item.mesh.get_aabb()
			boxes.append([item.name, box.grow(4.5)])
	var failures := 0
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
	for enemy in scene.get_node("Interceptors").get_children():
		var intersections := 0
		var example := ""
		var closest := INF
		for i in range(1200):
			var before: Vector3 = enemy.global_position
			enemy.advance(0.05)
			var after: Vector3 = enemy.global_position
			closest = minf(closest, after.distance_to(enemy.ship_center))
			for pair in boxes:
				var box: AABB = pair[1]
				if box.has_point(before) or box.has_point(after) or box.intersects_segment(before, after) != null:
					intersections += 1
					if example.is_empty():
						example = "%s t=%.2f pos=%s" % [pair[0], i * 0.05, str(after)]
		var ok := intersections == 0
		print("CLEARANCE ",enemy.name," boxes=",boxes.size()," hits=",intersections," nearest_center=",closest," example=",example," OK=",ok)
		if not ok:
			failures += 1
	print("CLEARANCE_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
