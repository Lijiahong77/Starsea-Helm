extends SceneTree
## 图形证据：模拟每面安装第二炮，保存左右上总览；以实际渲染图判定可见性。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	for sector in ["port", "starboard", "dorsal"]:
		scene._on_refit_changed(sector, 1, "重炮")
	await create_timer(1.0).timeout
	for feed_name in ["FeedPort", "FeedDorsal", "FeedStarboard"]:
		var feed: SubViewport = scene.get_node("LiveFeeds/" + feed_name)
		feed.get_texture().get_image().save_png("res://evidence/" + feed_name + "_two_turrets.png")
		print("CAPTURED_TWO_TURRET ", feed_name)
	scene.queue_free()
	quit()
