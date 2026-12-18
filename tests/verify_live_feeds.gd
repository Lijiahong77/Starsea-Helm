extends SceneTree
## 验证真实试玩场景含四路独立的世界相机和实时视口；渲染画面另做图形验收。

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var failures := 0
	for feed_name in ["FeedPort", "FeedRear", "FeedDorsal", "FeedStarboard"]:
		var feed := scene.find_child(feed_name, true, false) as SubViewport
		var ok := feed != null and feed.find_child("Camera3D", true, false) is Camera3D
		print(feed_name, " present=", ok)
		if not ok:
			failures += 1
	for entry in [["Screen_Port", "FeedPort"], ["Screen_Fore", "FeedRear"], ["Screen_Dorsal", "FeedDorsal"], ["Screen_Starboard", "FeedStarboard"]]:
		var screen := scene.get_node("Ship").find_child(entry[0], true, false)
		var surface := screen.find_child("LiveSurface", false, false) as MeshInstance3D if screen != null else null
		var viewport := scene.find_child(entry[1], true, false) as SubViewport
		var material := surface.material_override as StandardMaterial3D if surface != null else null
		var bound := material != null and material.albedo_texture == viewport.get_texture()
		print(entry[0], " live_texture_bound=", bound)
		if not bound:
			failures += 1
	print("LIVE_FEED_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
