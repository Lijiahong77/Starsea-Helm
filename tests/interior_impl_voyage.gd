extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/interior_impl_voyage.gd.
## Loads the configured entry. FORE 02 is the bow/main station, not legacy rear view 7.
const ENTRY := "res://features/gameplay/playable.tscn"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + msg)

func _run() -> void:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	check(entry == ENTRY, "configured voyage entry")
	if change_scene_to_file(entry) != OK:
		quit(1)
		return
	await scene_changed
	var game = current_scene
	var cabin := game.get_node_or_null("BridgeInterior") as Node3D
	check(cabin != null, "v01 interior installed on default entry")
	if cabin == null:
		quit(1)
		return
	check(game.camera == root.get_camera_3d(), "original PlayerCamera owns viewport")
	var eye: Node3D = cabin.find_child("Bridge_Eye", true, false)
	check(eye.global_position.is_equal_approx(game.camera.global_position), "asset Bridge_Eye aligned with existing camera")
	check(game.camera.global_position.is_equal_approx(Vector3(0,2.53,-1.53)) and game.camera.global_basis.is_equal_approx(Basis.IDENTITY), "unchanged opening eye / orientation")
	print("CABIN offset=", cabin.position, " eye=", eye.global_position)
	var opening: Transform3D = game.camera.global_transform
	var old_mesh: MeshInstance3D = game.get_node("Ship").find_child("Bridge_Floor", true, false)
	var outer_pose: Transform3D = game.main_yaw.global_transform
	var hull := game.get_node("Ship").find_child("Hull_Keel", true, false) as MeshInstance3D
	var art := game.get_node("Ship/PlayerExterior").find_child("舰壳 · 楔形蓝首与双折舷线",true,false) as MeshInstance3D
	check(game._feeds.size() == 4, "exactly four refreshed viewports")
	for row in [["Port","port",1],["Fore","fore",0],["Dorsal","dorsal",3],["Starboard","starboard",2]]:
		key(KEY_1)
		var display := cabin.find_child("Screen_" + row[0], true, false) as MeshInstance3D
		var vp := game.get_node("LiveFeeds/Feed" + row[0]) as SubViewport
		var cam := vp.get_camera_3d()
		check(display.material_override.albedo_texture == vp.get_texture() and vp.world_3d == root.world_3d and vp in game._feeds, row[0] + " live material and scheduled world feed")
		check(visible_to(display,game.camera) and not visible_to(old_mesh,cam) and not visible_to(hull,cam) and not visible_to(art,game.camera) and not visible_to(display,cam) and visible_to(art,cam), row[0] + " cockpit/exterior/feed layer isolation")
		if row[0] == "Fore": check((-cam.global_basis.z).dot(Vector3.FORWARD) > 0.98, "FORE camera truly looks over bow, not astern")
		var bounds := display.get_aabb()
		var front := bounds.end.y
		var c := display.to_global(Vector3(0,front,0))
		var p: Vector2 = game.camera.unproject_position(c)
		var hits := 0
		for fraction_x in [-0.8,0.0,0.8]:
			for fraction_z in [-0.8,0.0,0.8]:
				var point := display.to_global(Vector3(bounds.end.x*fraction_x,front,bounds.end.z*fraction_z))
				if game._screen_at_pointer(game.camera.unproject_position(point)) == row[1]: hits += 1
		check(hits == 9, "%s actual mesh pick %d/9" % [row[0], hits])
		var miss := display.to_global(Vector3(bounds.end.x * 1.12,front,0))
		check(game._screen_at_pointer(game.camera.unproject_position(miss)) != row[1], row[0] + " frame is not clickable")
		mouse(p, MOUSE_BUTTON_MIDDLE)
		mouse(p, MOUSE_BUTTON_LEFT)
		if row[1] != "fore":
			await process_frame
			var button := game._monitor_menu.find_child("Slot0",true,false) as Button
			check(game._monitor_menu.visible and button != null and not button.disabled, row[0] + " gun selection opened")
			if button != null:
				var center := button.get_global_rect().get_center()
				var motion := InputEventMouseMotion.new()
				motion.position = center
				motion.global_position = center
				root.push_input(motion,true)
				mouse(center, MOUSE_BUTTON_LEFT)
		check(game._view_index == row[2] and not game._ui_mode and not game._main_control, row[0] + " pointer selected station without takeover")
		if row[1] == "fore": check(game.camera.global_transform.is_equal_approx(opening), "FORE selects main station/original bridge pose")
		else: check(not visible_to(display,game.camera) and visible_to(art,game.camera) and not visible_to(old_mesh,game.camera), row[0]+" exterior sees fitted art only")
	key(KEY_5)
	check(game._view_index == 7 and (-game.camera.global_basis.z).dot(Vector3.BACK) > 0.99 and not game._main_control, "key 5 still observes astern")
	key(KEY_1)
	check(game.main_yaw.global_transform.is_equal_approx(outer_pose), "monitor selection did not move main joint")
	key(KEY_SPACE)
	check(game._battle_state == "active" and game._alive.size() > 0, "ordinary voyage departs and spawns wave")
	var muzzle_before: Transform3D = game.main_muzzle.global_transform
	if DisplayServer.get_name() != "headless":
		mouse(Vector2(640,360), MOUSE_BUTTON_RIGHT)
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(-60,-45)
		root.push_input(motion,true)
		mouse(Vector2(640,360), MOUSE_BUTTON_LEFT)
		check(game._main_control and not game.main_muzzle.global_transform.is_equal_approx(muzzle_before), "captured input aimed existing main joint")
	else:
		# Dummy display can't capture the OS pointer; exercise unchanged combat methods.
		game._aim_main_gun(0.12,0.09)
		game._fire_main_gun()
	var shot: Node3D = game.get_node("TrialProjectiles").get_child(0) if game.get_node("TrialProjectiles").get_child_count() else null
	check(shot != null and shot.global_position.is_equal_approx(game.main_muzzle.global_position) and shot.direction.dot(game.main_muzzle.global_basis.y.normalized()) > 0.999, "existing articulated muzzle emits real shot at posed joint")
	for pair in [[KEY_2,"port_0"], [KEY_3,"starboard_0"], [KEY_4,"dorsal_0"]]:
		key(pair[0])
		var rounds: Node = game.get_node("TrialProjectiles")
		var before := rounds.get_child_count()
		if DisplayServer.get_name() != "headless":
			mouse(Vector2(640,360), MOUSE_BUTTON_RIGHT)
			var aim := InputEventMouseMotion.new()
			aim.relative = Vector2(25,-32)
			root.push_input(aim,true)
			mouse(Vector2(640,360), MOUSE_BUTTON_LEFT)
		else:
			game._pitch += 0.064
			game._aim_sub_gun()
			game._fire_sub_gun()
		var pose: Dictionary = game.loadout_bridge.slots[pair[1]].adapter.muzzle_pose(0)
		var actual = rounds.get_child(before) if rounds.get_child_count() > before else null
		check(actual != null and actual.global_position.distance_to(pose.position) < 0.001 and actual.direction.dot(pose.direction) > 0.999, pair[1]+" live sub-shot follows installed gun joints")
	key(KEY_5)
	for mount in game._turret_health.keys(): game._apply_enemy_damage(mount,99999)
	check(game._battle_state == "defeat", "controlled defeat from exterior view")
	key(KEY_R)
	check(game._battle_state == "preparing" and game._view_index == 0 and game.camera.global_transform.is_equal_approx(opening) and not visible_to(old_mesh,game.camera) and game._feeds.size() == 4, "R restarts voyage at original eye with four art feeds")
	key(KEY_F2)
	await process_frame
	await process_frame
	var bench = current_scene
	if bench != null and bench.has_method("start_from_form"):
		bench.start_from_form()
		var arena = bench.arena
		check(arena != null and arena.get_node_or_null("BridgeInterior") == null and arena.get_node_or_null("LiveFeeds/FeedRear") != null and arena.get_node("Ship").find_child("Screen_Fore",true,false).has_node("LiveSurface"), "F2 real arena still uses whitebox and original aft signal")
	else: check(false,"F2 opened bench")
	unload_current_scene()
	await process_frame
	await process_frame
	print("INTERIOR_IMPL_FAILURES=", failures)
	quit(failures)

func visible_to(mesh: MeshInstance3D, cam: Camera3D) -> bool:
	return mesh.is_visible_in_tree() and (mesh.layers & cam.cull_mask) != 0

func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)

func mouse(pos: Vector2, index: MouseButton) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = index
		e.pressed = down
		root.push_input(e,true)
