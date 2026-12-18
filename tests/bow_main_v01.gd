extends SceneTree
## Run graphically with tests/v01_private_gui.py. No synthetic screenshot/shot marker:
## capture the actual viewport and a separate inspection camera in the live ship scene.
const OUT := "res://evidence/bow_main_v01/"
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func button(i: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = i
	e.pressed = down
	root.push_input(e, true)

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	check(im != null and im.save_png(OUT + label + ".png") == OK, "capture " + label)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use the private GUI launcher: this probe requires real rendering and captured-pointer events.")
		quit(1); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1); return
	await scene_changed
	game = current_scene
	if not game.has_method("_uses_voyage") or not is_instance_valid(game.enemy_factory):
		quit(1); return
	var base: MeshInstance3D = game.main_yaw.get_parent()
	var cap := base.find_child("短宽端环 · 封闭暗面", true, false) as MeshInstance3D
	if not cap:
		check(false, "v01 lip found"); quit(1); return
	var left := base.find_child("左宽肩圆盖", true, false) as Node3D
	var right := base.find_child("右宽肩圆盖", true, false) as Node3D
	check(base.layers == 0 and base.find_child("Main_Barrel", true, false).layers == 0, "no whitebox over skin")
	var count := 0
	for part: MeshInstance3D in base.find_children("*", "MeshInstance3D", true, false):
		if part.layers != 0 and part.is_visible_in_tree(): count += 1
	check(count == 66, "all 66 visible mesh parts retained: %d" % count)
	check(not game.main_yaw.is_ancestor_of(base.find_child("外扩多面底裙", true, false)) and left.get_parent() == game.main_yaw and cap.get_parent() == game.main_pitch, "fixed, yaw and pitch mesh parents")
	check(game.main_muzzle.name == "Main_Muzzle" and game.main_muzzle.get_parent().name == "Main_Barrel", "original live marker retained")
	game.trial_auto_enabled = false
	key(KEY_SPACE)
	check(game._wave_active(), "normal departure")
	button(MOUSE_BUTTON_RIGHT, true); button(MOUSE_BUTTON_RIGHT, false)
	check(game._main_control, "RMB takes bow")
	for delta in [Vector2(-3000,-1100), Vector2(3000,2200), Vector2.ZERO]:
		if delta == Vector2.ZERO:
			# Neutral for paired gameplay + close-up captures.
			game._set_view(0)
			if not game._main_control: button(MOUSE_BUTTON_RIGHT, true); button(MOUSE_BUTTON_RIGHT, false)
		else:
			var motion := InputEventMouseMotion.new(); motion.relative = delta
			root.push_input(motion, true)
			var yaw: float = game.main_yaw.rotation_degrees.y
			var pitch: float = game.main_pitch.rotation_degrees.x
			check(absf(yaw - (game.main_yaw_limit_degrees if delta.x < 0 else -game.main_yaw_limit_degrees)) < 0.01 and absf(pitch - (game.main_elevation_limit_degrees if delta.y < 0 else -game.main_pitch_limit_degrees)) < 0.01, "manual stops %.2f / %.2f" % [yaw,pitch])
		check(game.main_pitch.global_position.distance_to((left.global_position + right.global_position) * 0.5) < 0.001, "trunnions stay coaxial")
		check(game.main_muzzle.global_position.distance_to(lip(cap)) < 0.001 and game.main_muzzle.global_basis.y.normalized().dot(cap.global_basis.z.normalized()) > 0.99999, "live marker at actual lip center and axis")
	button(MOUSE_BUTTON_LEFT, true); button(MOUSE_BUTTON_LEFT, false)
	var shots := game.get_node("TrialProjectiles") as Node3D
	if shots.get_child_count() == 0: check(false,"manual shot"); quit(1); return
	var shot = shots.get_child(-1)
	check(shot.auto_source == "" and shot.global_position.distance_to(lip(cap)) < 0.001 and shot.direction.dot(cap.global_basis.z.normalized()) > 0.99999, "standard manual launch at lip")
	# Freeze a single simulated step for two views of exactly the same physical round.
	shot._physics_process(1.0 / 60.0)
	shot.set_physics_process(false)
	await capture("01_voyage_player_shot")
	var inspect := Camera3D.new()
	game.add_child(inspect)
	inspect.global_position = base.global_position + Vector3(5.2, 3.3, -3.8)
	inspect.look_at(base.global_position + Vector3(0, 1.0, -1.0))
	inspect.fov = 48
	inspect.set_cull_mask_value(19, false)
	inspect.make_current()
	game.get_node("Overlay").hide()
	await capture("02_voyage_inspection_shot")
	game.get_node("Overlay").show()
	game.camera.make_current()
	inspect.queue_free()
	button(MOUSE_BUTTON_RIGHT, true); button(MOUSE_BUTTON_RIGHT, false)
	check(not game._main_control, "RMB releases bow")
	var target: Node3D = game.get_node("Interceptors").get_child(0)
	for enemy in game.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.global_position = base.global_position + Vector3.BACK * 50
	var auto: Node = game.get_node("TrialAutoTurrets")
	check(auto._select_target("main") == null, "aft target rejected")
	target.global_position = base.global_position + Vector3(8, 4, -35)
	check(auto._select_target("main") == target and auto._fire_at("main", target), "standard auto tracks controlled target")
	var auto_shot = shots.get_child(-1)
	check(auto_shot.auto_source == "main" and auto_shot.global_position.distance_to(lip(cap)) < 0.001 and auto_shot.direction.dot(cap.global_basis.z.normalized()) > 0.99999, "standard auto shot matches freshly turned lip")
	print("BOW_MAIN_V01 failures=", failures)
	quit(failures)

func lip(cap: MeshInstance3D) -> Vector3:
	# Independent measurement: the authored cap is turned through 180 degrees;
	# its forward rim is the maximum local Z plane, not its object origin.
	var bounds := cap.get_aabb()
	var center := bounds.get_center()
	center.z = bounds.end.z
	return cap.to_global(center)
