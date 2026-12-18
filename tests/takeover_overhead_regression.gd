extends SceneTree
# Controlled integrated scene, directly installed loadouts; does not assert visual visibility.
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
 var aim := -Basis.from_euler(Vector3(g._pitch, g._yaw, 0)).z
 var camera_forward: Vector3 = -g.camera.global_basis.z
 var angle := rad_to_deg(acos(clampf(aim.dot(camera_forward), -1.0, 1.0)))
 var physical_angle := rad_to_deg(atan2(g.camera_point_defense_height, g.camera_point_defense_back))
 # User requested a modest pitch; the old >=10° requirement was too aggressive.
 var ok := angle > 0.0 and angle <= 6.0 and physical_angle > 0.0
 print("%s overhead camera tilt %.2f degrees, elevated position %.2f degrees" % ["PASS" if ok else "FAIL", angle, physical_angle])
 g.queue_free()
 await process_frame
 quit(0 if ok else 1)
