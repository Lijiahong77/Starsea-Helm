extends SceneTree
## Graphical event-driven replay. No health, progression, spawn, aim-transform or cooldown writes.
## Optional OPENING_EVIDENCE directory receives actual rendered frames.
var game: Node
var manual_shots: Array = []
var manual_hits := 0
var auto_hits := 0
var cleared: Array = []
var evidence := OS.get_environment("OPENING_EVIDENCE")

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: quit(1)
	return ok

func key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		root.push_input(e, true)

func click(p: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = p
	move.global_position = p
	root.push_input(move, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = which
		e.position = p
		e.global_position = p
		e.pressed = down
		root.push_input(e, true)

func aim_at(direction: Vector3) -> void:
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := asin(clampf(direction.normalized().y, -1.0, 1.0))
	var m := InputEventMouseMotion.new()
	m.relative = -Vector2(wrapf(yaw - game._yaw, -PI, PI), pitch - game._pitch) / game.MOUSE_SENSITIVITY
	root.push_input(m, true)

func capture(label: String) -> void:
	if evidence.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(evidence.path_join(label + ".png")) != OK:
		push_error("Failed to capture " + label)
		quit(1)

func on_projectile(shot: Node) -> void:
	if shot.auto_source == "":
		manual_shots.append([game._wave_index, game._sector, game._slot, shot.speed, shot.damage])

func on_hit(_hp: float, _destroyed: bool, source: String) -> void:
	if source.is_empty(): manual_hits += 1
	else: auto_hits += 1

func run() -> void:
	if not require(DisplayServer.get_name() != "headless", "requires graphical mouse capture"): return
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	if not require(change_scene_to_file(scene) == OK, "load project default " + scene): return
	await scene_changed
	game = current_scene
	if not require(game.has_method("_equip_model") and game._battle_state == "preparing" and game.progression.cleared_total == 0 and game._alive.is_empty() and not game.progression.is_variant_unlocked("gatling"), "fresh preparation; rapid locked"): return
	game.playable_wave_cleared.connect(func(wave: int): cleared.append(wave))
	game.get_node("TrialProjectiles").child_entered_tree.connect(on_projectile)
	var bridge_pose: Transform3D = game.camera.global_transform
	await capture("01_preparation")
	for wave in [1, 2, 3]:
		key(KEY_SPACE)
		await physics_frame
		if not require(game._battle_state == "active" and game._wave_index == wave and not game._alive.is_empty(), "Space starts wave %d" % wave): return
		var enemies: Array = game.get_node("Interceptors").get_children()
		for e in enemies: e.damaged.connect(on_hit)
		var initial_count := enemies.size()
		if wave < 3:
			var remaining_ticks := 0
			while game._battle_state == "active" and remaining_ticks < 7200:
				await physics_frame
				remaining_ticks += 1
			print("NATURAL wave=", wave, " spawned=", initial_count, " defeated=", game._destroyed_count, " manual_hits_total=", manual_hits, " auto_hits_total=", auto_hits, " wait_ticks=", remaining_ticks, " hp=", game._turret_health)
			if not require(game._battle_state == "preparing" and game._alive.is_empty() and game._destroyed_count == initial_count and cleared.count(wave) == 1 and game.progression.cleared_total == wave, "natural clear credited exactly once"): return
			if not require(manual_shots.is_empty() and auto_hits > 0 and game.loadout.port == ["point_defense", ""], "auto clear does not change installed guns"): return
			if not require(await preload("res://tests/voyage_arrival.gd").wait_for_dock(game), "automatic arrival, not autostart"): return
			await capture("wave%d_clear" % wave)
			if wave == 1:
				if not require(not game.progression.is_variant_unlocked("gatling") and not game.progression.is_slot_unlocked("port2"), "first clear leaves rapid and left 2 locked"): return
				continue
			if not require(game.progression.is_slot_unlocked("port2") and game.progression.equipped("port2").is_empty(), "left 2 available and empty"): return
			key(KEY_B)
			await process_frame
			if not require(game._refit.visible and game.progression.is_variant_unlocked("gatling"), "B opens refit after natural unlock"): return
			click(game._refit.find_child("Slot_port_0", true, false).get_global_rect().get_center())
			click(game._refit.find_child("Model_rapid", true, false).get_global_rect().get_center())
			if not require(game.loadout.port[0] == "rapid" and game.progression.equipped("port") == "gatling", "mouse installs rapid on port 1"): return
			await capture("04_refit_rapid")
			click(game._refit.find_child("Back", true, false).get_global_rect().get_center())
			if not require(not game._refit.visible and not game._ui_mode, "Back closes refit"): return
			continue
		var target: Node3D = enemies[0]
		for e in enemies:
			if e.global_position.x < target.global_position.x: target = e
		var feed: Camera3D = game.get_node("LiveFeeds/FeedPort/Camera3D")
		if not require(feed.is_position_in_frustum(target.global_position), "live port feed covers naturally spawned threat"): return
		var screen: Node3D = game.get_node("Ship").find_child("Screen_Port", true, false)
		aim_at(screen.global_position - game.camera.global_position)
		var point: Vector2 = game.camera.unproject_position(screen.global_position)
		if not require(root.get_visible_rect().has_point(point), "monitor center on screen after mouse look"): return
		click(point, MOUSE_BUTTON_MIDDLE)
		click(point)
		await process_frame
		var choice := game._monitor_menu.find_child("Slot0", true, false) as Button
		if not require(game._monitor_menu.visible and choice != null and not choice.disabled, "monitor click opens available port slots"): return
		await capture("wave%d_monitor" % wave)
		click(choice.get_global_rect().get_center())
		if not require(game._sector == "port" and game._slot == 0 and game._view_index == 1 and not game._main_control, "GUI selects port 1, without taking control"): return
		var center := root.get_visible_rect().get_center()
		click(center, MOUSE_BUTTON_RIGHT)
		if not require(game._main_control and game._sub_follow_active, "right click takes control"): return
		var model := "rapid"
		var variant := "gatling"
		var cfg: Dictionary = game.progression.variant_info(variant)
		var adapter = game.loadout_bridge.slots.port_0.adapter
		if not require(adapter.model_id == model and game.loadout_bridge.config("port_0") == cfg, "correct physical model and weapon config: " + model): return
		# Aim assistance belongs to this test: observe a naturally moving target, send mouse movement only.
		for i in range(2):
			var pose: Dictionary = adapter.muzzle_pose(0)
			var lead: Vector3 = game.get_node("TrialAutoTurrets")._lead(pose.position, target, cfg.projectile_speed)
			aim_at(lead - pose.position)
			await physics_frame
		var before := manual_shots.size()
		var hits_before := manual_hits
		click(center)
		if not require(manual_shots.size() == before + 1 and manual_shots.back() == [wave, "port", 0, cfg.projectile_speed, cfg.projectile_damage], "left click creates one manual %s projectile: %s" % [model, manual_shots.back() if manual_shots.size() > before else []]): return
		await capture("wave%d_manual" % wave)
		for i in range(50):
			if manual_hits > hits_before: break
			await physics_frame
		if not require(manual_hits == hits_before + 1, "manual %s shot damages a live target" % model): return
		key(KEY_1)
		if not require(game._view_index == 0 and not game._main_control and game.camera.global_transform.is_equal_approx(bridge_pose), "1 returns to original bridge pose and releases mount"): return
	print("NATURAL_OPENING_REFIT PASS manual_shots=", manual_shots, " clears=", cleared)
	quit(0)
