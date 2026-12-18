extends SceneTree
## 图形后端探针：真实渲染四路，采样两帧检查变化，并保存可审看图片。
## 不改变生产场景：移动方块是场景中的明确标记目标，非敌人或战斗验证。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	# 专门用于渲染更新的测试保留旧橙色运动标记；正式试玩场景默认隐藏。
	scene.get_node("TrialContacts").visible = true
	await create_timer(1.0).timeout
	var names := ["FeedPort", "FeedRear", "FeedDorsal", "FeedStarboard"]
	var before: Array[Image] = []
	for feed_name in names:
		var feed := scene.find_child(feed_name, true, false) as SubViewport
		before.append(feed.get_texture().get_image())
	await create_timer(1.3).timeout
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence"))
	var failures := 0
	for i in range(names.size()):
		var feed := scene.find_child(names[i], true, false) as SubViewport
		var after := feed.get_texture().get_image()
		var changes := 0
		for y in range(0, after.get_height(), 2):
			for x in range(0, after.get_width(), 2):
				var a := after.get_pixel(x, y)
				var b := before[i].get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.08:
					changes += 1
		var status := changes > 8
		print(names[i], " CHANGED_SAMPLES=", changes, " OK=", status)
		if not status:
			failures += 1
		after.save_png("res://evidence/" + names[i] + ".png")
	var player_image := root.get_texture().get_image()
	player_image.save_png("res://evidence/bridge_live_feeds.png")
	print("GRAPHICAL_FEED_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
