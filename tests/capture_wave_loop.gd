extends SceneTree
## 受控清波后截取真实舰桥／改装／第二波画面，不代表自然战斗时长。
func _initialize() -> void:
	_run.call_deferred()
func key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e
func capture_image(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://evidence/wave_loop/" + name + ".png")
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.trial_auto_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/wave_loop"))
	scene._input(key(KEY_SPACE))
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.take_trial_damage(1000.0)
	await create_timer(0.2).timeout
	await capture_image("clear")
	scene._input(key(KEY_B))
	await create_timer(0.2).timeout
	await capture_image("refit")
	scene._input(key(KEY_ESCAPE))
	scene._input(key(KEY_SPACE))
	await create_timer(0.5).timeout
	await capture_image("wave2")
	print("WAVE_CAPTURE_STATE=",scene._battle_state," INDEX=",scene._wave_index)
	scene.queue_free()
	quit(0)
