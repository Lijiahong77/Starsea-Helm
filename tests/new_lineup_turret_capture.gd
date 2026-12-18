extends SceneTree
const ADAPTER = preload("res://features/turrets/turret_adapter.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	scene.get_node("Overlay").visible = false
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.global_position = Vector3(-30, 26, 35)
	camera.look_at(Vector3(0, 2, 8), Vector3.UP)
	camera.current = true
	var adapters: Array = []
	var number := 0
	for sector in ["port", "starboard", "dorsal"]:
		for slot in range(2):
			var a = ADAPTER.new()
			if not a.bind_slot(scene.get_node("Ship"), sector, slot) or not a.install(ADAPTER.IDS[number]):
				printerr("capture install failed")
				quit(1)
				return
			a.original_base.visible = true
			a.original_yaw.rotation.y = 0.0
			a.original_pitch.rotation.x = 0.0
			a.sync_joints()
			adapters.append(a)
			number += 1
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://features/turrets/turrets_ship_a.png")
	adapters[0].install("area")
	adapters[1].install("lance")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://features/turrets/turrets_ship_b.png")
	var focus: Vector3 = adapters[0].original_base.global_position
	camera.global_position = focus + Vector3(-6, 4, 7)
	camera.look_at(focus + Vector3.UP * 0.5, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://features/turrets/turrets_close.png")
	print("GRAPHICAL_TURRET_CAPTURE=3")
	scene.queue_free()
	quit(0)
