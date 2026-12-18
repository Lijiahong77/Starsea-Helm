extends SceneTree
# Graphical-only controlled probe. Direct installs bypass progression; no combat input.
# Run only when the editor/user is ready: the base scene captures the mouse.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 if DisplayServer.get_name() == "headless":
  print("FAIL requires graphical rendering")
  quit(1)
  return
 var packed := load("res://features/gameplay/playable.tscn") as PackedScene
 if packed == null:
  quit(1)
  return
 var g = packed.instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
 var dir := "res://evidence/takeover_overhead_trial"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
 var count := 0
 for sector in ["port", "starboard", "dorsal"]:
  for slot in range(2):
   var key := "%s_%d" % [sector, slot]
   g._turret_health[key] = 80.0
   g._sector = sector
   g._slot = slot
   for pair in [["point_defense", "flak"], ["rapid", "gatling"], ["lance", "lance"]]:
    if not g.loadout_bridge.install(sector, slot, pair[0], pair[1]):
     print("FAIL install ", key, " ", pair[0])
     quit(1)
     return
    g.loadout[sector][slot] = pair[0]
    g._set_view(g.SECTOR_VIEWS[sector][slot])
    g._main_control = true
    g._sub_follow_active = true
    g.get_node("Overlay/Crosshair").visible = true
    g._update_instructions()
    var ref: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2]
    var center := atan2(-ref.x, -ref.z)
    var lim: float = deg_to_rad(g.dorsal_yaw_limit_degrees if sector == "dorsal" else g.sub_yaw_limit_degrees)
    var samples := [["neutral", 0.0, 0.0], ["left_depression", -lim, -deg_to_rad(g.sub_depression_limit_degrees)], ["right_depression", lim, -deg_to_rad(g.sub_depression_limit_degrees)], ["elevation", 0.0, deg_to_rad(g.sub_elevation_limit_degrees)]]
    if sector == "dorsal":
     samples.append(["quarter_left_depression", -PI / 2.0, -deg_to_rad(g.sub_depression_limit_degrees)])
     samples.append(["quarter_right_depression", PI / 2.0, -deg_to_rad(g.sub_depression_limit_degrees)])
    for sample in samples:
     g._yaw = center + sample[1]
     g._pitch = sample[2]
     g._aim_sub_gun()
     g._apply_rotation()
     g.loadout_bridge.sync_visuals()
     g._update_takeover_reticle()
     await process_frame
     await RenderingServer.frame_post_draw
     var path := "%s/%s_%s_%s.png" % [dir, key, pair[0], sample[0]]
     var err := root.get_texture().get_image().save_png(path)
     if err != OK:
      print("FAIL screenshot ", path, " error=", err)
      quit(1)
      return
     count += 1
 print("CAPTURES=", count, " PATH=", dir)
 g.queue_free()
 await process_frame
 quit(0)