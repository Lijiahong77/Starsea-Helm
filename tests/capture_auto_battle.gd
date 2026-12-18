extends SceneTree
## 未强制敌机位置，观察正常战斗中实际自动弹和玩家舰桥画面。
var auto_counts := {}
func _initialize() -> void:
	_run.call_deferred()
func _on_shot(node: Node) -> void:
	var source = node.get("auto_source")
	if source is String and not (source as String).is_empty():
		auto_counts[source] = int(auto_counts.get(source, 0)) + 1
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.get_node("TrialProjectiles").child_entered_tree.connect(_on_shot)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/auto_battle"))
	var last := 0.0
	for moment in [3.0, 6.0, 10.0, 15.0]:
		await create_timer(moment - last).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://evidence/auto_battle/t%02d_bridge.png" % int(moment))
		print("T=",moment," AUTO_SHOTS=",auto_counts," STATE=",scene._battle_state," ENEMIES=",scene.get_node("Interceptors").get_child_count())
		last = moment
	scene.queue_free()
	quit(0)
