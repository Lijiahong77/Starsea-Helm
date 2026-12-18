extends SceneTree
## 图形环境验证主炮保持 40° 上仰，并符合新版 5° 试玩下俯限制。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	await process_frame
	var up := InputEventMouseMotion.new()
	up.relative = Vector2(0, -600)
	Input.parse_input_event(up)
	await process_frame
	var up_degrees: float = rad_to_deg(scene.main_pitch.rotation.x)
	var camera_up: float = rad_to_deg(scene.camera.rotation.x)
	var upward_ok: bool = up_degrees >= 34.9 and absf(camera_up - up_degrees) < 0.01
	print("MAX_UP=", up_degrees, " CAMERA=", camera_up, " OK=", upward_ok)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://evidence/main_gun_elevation.png")
	var down := InputEventMouseMotion.new()
	down.relative = Vector2(0, 1200)
	Input.parse_input_event(down)
	await process_frame
	var down_degrees: float = rad_to_deg(scene.main_pitch.rotation.x)
	var down_ok: bool = absf(down_degrees + 5.0) < 0.01
	print("MAX_DOWN=", down_degrees, " OK=", down_ok)
	scene.queue_free()
	quit(0 if upward_ok and down_ok else 1)
