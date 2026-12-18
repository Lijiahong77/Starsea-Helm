extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var game = (load("res://features/gameplay/playable.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/hermes/profiles/gamedev-master/cache/scratch/new_full_cockpit.png")
	game._open_refit()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/hermes/profiles/gamedev-master/cache/scratch/new_full_refit.png")
	print("Captured cockpit and refit, no combat forced")
	game.queue_free()
	await process_frame
	quit()
