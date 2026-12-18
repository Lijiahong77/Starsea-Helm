extends SceneTree
# Provisional camera-only tuning; reticle behavior remains unchanged.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var g = load("res://features/gameplay/playable.tscn").instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 g._select_sector("port", 0)
 g._sub_follow_active = true
 g._aim_sub_gun()
 g._apply_rotation()
 g._update_takeover_reticle()
 var center: Vector2 = root.get_visible_rect().size * 0.5
 var reticle: Control = g.get_node("Overlay/Crosshair")
 var pos: Vector2 = reticle.position + reticle.size * 0.5
 var vertical_offset: float = absf(pos.y - center.y) / root.get_visible_rect().size.y
 var valid: bool = g.camera_point_defense_height > 1.3 and g.camera_point_defense_height < 2.0 and g.camera_point_defense_back < 3.5 and g.takeover_look_down_degrees > 0.0 and g.takeover_look_down_degrees <= 6.0 and vertical_offset < 0.15
 print("GENTLE_CAMERA ", "PASS" if valid else "FAIL", " height=", g.camera_point_defense_height, " back=", g.camera_point_defense_back, " tilt=", g.takeover_look_down_degrees, " reticle_offset_fraction=", vertical_offset)
 g.queue_free()
 await process_frame
 quit(0 if valid else 1)
