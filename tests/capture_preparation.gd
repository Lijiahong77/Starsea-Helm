extends SceneTree
## 捕获真实舰桥准备及开战画面，固定流程，仅供视觉检查。
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/preparation"))
	root.get_texture().get_image().save_png("res://evidence/preparation/ready.png")
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	scene._input(event)
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://evidence/preparation/battle.png")
	print("CAPTURE_STATE=",scene._battle_state)
	scene.queue_free()
	quit(0)
