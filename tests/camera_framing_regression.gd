extends SceneTree
# Controlled integration probe: installs models directly, bypassing progression.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var g = load("res://features/gameplay/playable.tscn").instantiate()
 root.add_child(g)
 await process_frame
 var properties := {}
 for p in g.get_property_list(): properties[p.name] = true
 if not properties.has("camera_point_defense_back") or not properties.has("camera_rapid_back"):
  print("FAIL per-model camera framing controls missing")
  g.queue_free()
  await process_frame
  quit(1)
  return
 g.camera_point_defense_height = 2.0
 g.camera_rapid_height = 2.0
 g.camera_point_defense_back = 1.1
 g.camera_rapid_back = 3.2
 g._select_sector("port", 0)
 g._sub_follow_active = true
 g._aim_sub_gun()
 var first: Vector3 = g.camera.global_position
 g.loadout_bridge.install("port", 0, "rapid", "gatling")
 g.loadout.port[0] = "rapid"
 g._aim_sub_gun()
 var second: Vector3 = g.camera.global_position
 var delta: float = first.distance_to(second)
 var ok := absf(delta - 2.1) < 0.001
 print("%s per-model back distance changes active takeover pose: %.3f" % ["PASS" if ok else "FAIL", delta])
 g.queue_free()
 await process_frame
 quit(0 if ok else 1)
