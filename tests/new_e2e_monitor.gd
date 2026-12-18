extends SceneTree
## Graphical integration probe. Forced enemy is moved manually; natural wave is separate.
const OUT := "D:/hermes/profiles/gamedev-master/cache/scratch/monitor_e2e"
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void: run.call_deferred()
func button(pos: Vector2, which: MouseButton) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
func grab() -> void:
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
func diff(a: Image, b: Image) -> int:
	var n := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var c := a.get_pixel(x,y)
			var d := b.get_pixel(x,y)
			if absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b) > 0.08: n += 1
	return n
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	game.trial_auto_enabled = false # controlled portion only
	root.add_child(game)
	await grab()
	root.get_texture().get_image().save_png(OUT + "/controlled_cockpit_initial.png")
	var enemy: Node3D = game.enemy_factory.spawn_enemy("interceptor", Vector3.ZERO, game.get_node("Interceptors"))
	enemy.set_physics_process(false)
	for entry in [["Screen_Port", "FeedPort", "port", 1], ["Screen_Fore", "FeedRear", "rear", 7], ["Screen_Dorsal", "FeedDorsal", "dorsal", 3], ["Screen_Starboard", "FeedStarboard", "starboard", 2]]:
		var screen: MeshInstance3D = game.get_node("Ship").find_child(entry[0], true, false)
		var surface: MeshInstance3D = screen.get_node("LiveSurface")
		var feed: SubViewport = game.get_node("LiveFeeds").get_node(entry[1])
		var cam: Camera3D = feed.get_node("Camera3D")
		check(surface.material_override.albedo_texture == feed.get_texture(), entry[1] + " actual screen bound to feed")
		var center: Vector3 = cam.global_position - cam.global_basis.z * 22.0
		enemy.global_position = center - cam.global_basis.x * 4.0
		await grab()
		var a := feed.get_texture().get_image()
		a.save_png(OUT + "/" + entry[1] + "_forced_a.png")
		enemy.global_position = center + cam.global_basis.x * 4.0
		await grab()
		var b := feed.get_texture().get_image()
		b.save_png(OUT + "/" + entry[1] + "_forced_b.png")
		var changed := diff(a,b)
		print("FORCED ", entry[1], " changed_samples=", changed)
		check(changed > 8, entry[1] + " rendered change with controlled enemy motion")
		game._set_view(0)
		game.camera.look_at(screen.global_position, Vector3.UP)
		await grab()
		root.get_texture().get_image().save_png(OUT + "/cockpit_" + entry[2] + "_forced.png")
		var p: Vector2 = game.camera.unproject_position(screen.global_position)
		await button(p, MOUSE_BUTTON_MIDDLE)
		await button(p, MOUSE_BUTTON_LEFT)
		if entry[2] != "rear":
			await process_frame
			var choice := game._monitor_menu.find_child("Slot0", true, false) as Button
			check(game._monitor_menu.visible and choice != null, entry[2] + " menu visible")
			if choice != null:
				var pos := choice.get_global_rect().get_center()
				var motion := InputEventMouseMotion.new()
				motion.position = pos
				motion.global_position = pos
				Input.parse_input_event(motion)
				await process_frame
				await button(pos, MOUSE_BUTTON_LEFT)
		check(game._view_index == entry[3] and not game._ui_mode, entry[2] + " actual click selects view")
		if entry[2] == "rear":
			# Start wave while in rear; automation remains off so shots are attributable to input.
			game._start_trial_battle()
			var before: int = game.get_node("TrialProjectiles").get_child_count()
			await button(Vector2(640,360), MOUSE_BUTTON_RIGHT)
			await button(Vector2(640,360), MOUSE_BUTTON_LEFT)
			check(not game._main_control and game.get_node("TrialProjectiles").get_child_count() == before, "rear right/left cannot take over or fire")
			# Reset to preparation; the injected enemy was removed by wave start.
			game._restart_playable()
			enemy = game.enemy_factory.spawn_enemy("interceptor", Vector3.ZERO, game.get_node("Interceptors"))
			enemy.set_physics_process(false)
	game.queue_free()
	await process_frame
	# Fresh unmodified defaults for natural wave. Only start is injected.
	var natural = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(natural)
	await grab()
	natural._start_trial_battle()
	var start := Time.get_ticks_msec()
	var initial: Array = []
	for e in natural.get_node("Interceptors").get_children(): initial.append([e, e.global_position])
	await create_timer(8.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "/natural_cockpit_8s.png")
	print("NATURAL elapsed_ms=", Time.get_ticks_msec()-start, " state=", natural._battle_state, " initial=", initial.size(), " surviving=", natural.get_node("Interceptors").get_child_count())
	for item in initial:
		if is_instance_valid(item[0]): print("NATURAL moved=", item[0].global_position.distance_to(item[1]))
	for feed in natural.get_node("LiveFeeds").get_children():
		feed.get_texture().get_image().save_png(OUT + "/natural_" + str(feed.name) + "_8s.png")
	natural.queue_free()
	await process_frame
	print("MONITOR_E2E_FAILURES=", failures, " evidence=", OUT)
	quit(failures)
