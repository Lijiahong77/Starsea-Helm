extends SceneTree
## Ordinary first encounter in the isolated playable project. No enemy edits, forced hits or loadout changes.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK: quit(1); return
	await scene_changed
	var game = current_scene
	if not game.has_node("BridgeInterior"): quit(1); return
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = pressed
		root.push_input(key,true)
	var count: int = game._alive.size()
	if count == 0 or game.voyage_phase != "battle": quit(1); return
	for tick in 7200:
		await physics_frame
		if tick == 180 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png("res://evidence/v01-first-leg.png") != OK: quit(1);return
		if game.voyage_phase == "docked":
			print("V01_FIRST_LEG initial=", count, " cleared=",game.progression.crisis_cleared," station=",game.voyage_panel.title.text," ticks=",tick)
			quit(0 if game.progression.crisis_cleared == 1 else 1); return
		if game.voyage_phase == "defeat": break
	quit(1)
