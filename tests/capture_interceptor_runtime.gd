extends SceneTree
## 实际相机/监控捕获，无强制移动敌机；橙色占位目标保持隐藏。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/interceptor"))
	for seconds in [2.0, 6.0, 6.0]:
		await create_timer(seconds).timeout
		await RenderingServer.frame_post_draw
		var stamp := "t%d" % int(Time.get_ticks_msec() / 1000)
		for name in ["FeedPort", "FeedRear", "FeedDorsal", "FeedStarboard"]:
			var feed: SubViewport = scene.get_node("LiveFeeds/" + name)
			feed.get_texture().get_image().save_png("res://evidence/interceptor/" + stamp + "_" + name + ".png")
		root.get_texture().get_image().save_png("res://evidence/interceptor/" + stamp + "_bridge.png")
		for rig in scene.get_node("Interceptors").get_children():
			print("RENDERED ", stamp, " ", rig.name, " position=", rig.global_position)
	scene.queue_free()
	quit()
