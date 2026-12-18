extends SceneTree
# Controlled takeover: screen-space pivot is a framing proxy, not an occlusion test.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var g = load("res://features/gameplay/playable.tscn").instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 var failures := 0
 var cases := 0
 for sector in ["port", "starboard", "dorsal"]:
  for slot in range(2):
   g._sector = sector
   g._slot = slot
   for pair in [["point_defense", "flak"], ["rapid", "gatling"], ["lance", "lance"]]:
    if not g.loadout_bridge.install(sector, slot, pair[0], pair[1]):
     print("FAIL install ", sector, slot, pair)
     failures += 1
     continue
    var ref: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2]
    g._yaw = atan2(-ref.x, -ref.z)
    for pitch in [0.0, deg_to_rad(g.sub_elevation_limit_degrees)]:
     g._pitch = pitch
     g._sub_follow_active = true
     g._aim_sub_gun()
     g._apply_rotation()
     var pivot: Vector3 = g._sub_joint("Pitch").global_position
     var screen: Vector2 = g.camera.unproject_position(pivot)
     var height: float = root.get_visible_rect().size.y
     var fraction := screen.y / height
     cases += 1
     if g.camera.is_position_behind(pivot) or fraction < 0.55 or fraction > 0.90:
      print("FAIL pivot framing ", sector, "_", slot, " ", pair[0], " pitch=", pitch, " screen_y=", fraction)
      failures += 1
 print("PIVOT_FRAMING cases=", cases, " failures=", failures)
 g.queue_free()
 await process_frame
 quit(1 if failures else 0)
