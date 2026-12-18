extends SceneTree
# Controlled models/slots and angles; calls the real firing method directly.
var failures := 0
var cases := 0
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var packed := load("res://features/gameplay/playable.tscn") as PackedScene
 if packed == null:
  quit(1)
  return
 var g = packed.instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 g._battle_state = "active"
 for sector in ["port", "starboard", "dorsal"]:
  for slot in range(2):
   var key := "%s_%d" % [sector, slot]
   g._turret_health[key] = 80.0
   g._sector = sector
   g._slot = slot
   for pair in [["point_defense", "flak"], ["rapid", "gatling"], ["lance", "lance"]]:
    if not g.loadout_bridge.install(sector, slot, pair[0], pair[1]):
     print("FAIL install ", key, " ", pair[0])
     failures += 1
     continue
    var adapter = g.loadout_bridge.slots[key].adapter
    var ref: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2]
    var center := atan2(-ref.x, -ref.z)
    var limit: float = deg_to_rad(g.dorsal_yaw_limit_degrees if sector == "dorsal" else g.sub_yaw_limit_degrees)
    for sample in [[0.0, 0.0], [-limit, -deg_to_rad(g.sub_depression_limit_degrees)], [limit, -deg_to_rad(g.sub_depression_limit_degrees)], [0.0, deg_to_rad(g.sub_elevation_limit_degrees)]]:
     g._yaw = center + sample[0]
     g._pitch = sample[1]
     g._sub_follow_active = true
     g._aim_sub_gun()
     g._apply_rotation()
     adapter.sync_joints()
     var pose: Dictionary = adapter.muzzle_pose(0)
     var shot = g._fire_sub_gun()
     cases += 1
     if shot == null or shot.global_position.distance_to(pose.position) > 0.001 or shot.direction.dot(pose.direction) < 0.9999:
      print("FAIL muzzle ", key, " ", pair[0], " ", sample)
      failures += 1
     if shot != null:
      shot.queue_free()
 print("CAMERA_SHOTS cases=", cases, " failures=", failures)
 g.queue_free()
 await process_frame
 quit(failures)
