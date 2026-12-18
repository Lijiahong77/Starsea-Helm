extends SceneTree
# Controlled default left-side takeover view, graphical renderer only.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var g = load("res://features/gameplay/playable.tscn").instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
 g._select_sector("port", 0)
 g._sub_follow_active = true
 g._main_control = true
 g.get_node("Overlay/Crosshair").visible = true
 g._aim_sub_gun()
 g._apply_rotation()
 g.loadout_bridge.sync_visuals()
 g._update_takeover_reticle()
 await process_frame
 await RenderingServer.frame_post_draw
 var path := "res://evidence/takeover_gentle_port.png"
 var error := root.get_texture().get_image().save_png(path)
 print("GENTLE_CAPTURE path=", path, " error=", error)
 g.queue_free()
 await process_frame
 quit(0 if error == OK else 1)
