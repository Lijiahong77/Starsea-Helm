extends SceneTree
## 不强制移动敌机：同时采集真实舰桥和四路实时监控，检查新绕飞与进攻。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/orbit_review"))
	var elapsed := 0.0
	for moment in [3.0, 8.0, 14.0, 21.0]:
		await create_timer(moment - elapsed).timeout
		await RenderingServer.frame_post_draw
		var stamp := "t%02d" % int(moment)
		for name in ["FeedPort", "FeedRear", "FeedDorsal", "FeedStarboard"]:
			var feed: SubViewport = scene.get_node("LiveFeeds/" + name)
			feed.get_texture().get_image().save_png("res://evidence/orbit_review/" + stamp + "_" + name + ".png")
		root.get_texture().get_image().save_png("res://evidence/orbit_review/" + stamp + "_bridge.png")
		for enemy in scene.get_node("Interceptors").get_children():
			print(stamp, " ", enemy.name, " phase=", enemy.phase, " position=", enemy.global_position)
		elapsed = moment
	scene.queue_free()
	quit(0)
