extends SceneTree
## On a private graphical desktop only. Pass an existing output dir after --.
## Forces cue phases, not a natural clear. Does not hide the HUD or change a camera.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Graphical display required; use station_cues_sightlines.gd for the headless geometry check")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Pass the output directory after --")
		quit(1)
		return
	var scene: Node = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(scene)
	var script := load("res://features/voyage/station_cues.gd") as Script
	var cues: Node3D
	for child in scene.get_children():
		if child.get_script() == script:
			cues = child
	if not cues:
		cues = script.new()
		scene.add_child(cues)
	for phase in ["cruise", "approach", "docked", "battle"]:
		cues.call("set_phase", phase, 1)
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var views := {"Bridge":root}
		for feed in scene.get_node("LiveFeeds").get_children():
			views[feed.name] = feed
		for id in views:
			var image: Image = views[id].get_texture().get_image()
			if not image or image.save_png(args[0].path_join("%s_%s.png" % [phase, id])) != OK:
				push_error("Render capture failed: %s %s" % [phase, id])
				quit(1)
				return
	print("STATION_RENDER captured 4 phases x 5 actual viewports")
	scene.queue_free()
	await process_frame
	quit(0)
