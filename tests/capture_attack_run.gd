extends SceneTree
## 不干预敌机、实际舰桥相机的分时观察；不等同玩家手感验收。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var last := 0.0
	for moment in [3.0, 6.0, 10.0, 15.0]:
		await create_timer(moment - last).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://evidence/attack_run_%d.png" % int(moment))
		for enemy in scene.get_node("Interceptors").get_children():
			print("T=",moment," ",enemy.name," phase=",enemy.phase," position=",enemy.global_position)
		last = moment
	scene.queue_free()
	quit(0)
