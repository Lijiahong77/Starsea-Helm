extends SceneTree
# Graphical controlled test: installs bypass progression; injected input, no enemy simulation.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 if DisplayServer.get_name() == "headless":
  print("FAIL graphical backend required")
  quit(1)
  return
 var g = load("res://features/gameplay/playable.tscn").instantiate()
 g.trial_auto_enabled = false
 root.add_child(g)
 await process_frame
 var failures := 0
 var cases := 0
 var max_error := 0.0
 var right := InputEventMouseButton.new()
 right.button_index = MOUSE_BUTTON_RIGHT
 right.pressed = true
 var left := InputEventMouseButton.new()
 left.button_index = MOUSE_BUTTON_LEFT
 left.pressed = true
 var motion := InputEventMouseMotion.new()
 motion.relative = Vector2(12, -8)
 for sector in ["port", "starboard", "dorsal"]:
  for slot in range(2):
   var key := "%s_%d" % [sector, slot]
   for pair in [["point_defense", "flak"], ["rapid", "gatling"], ["lance", "lance"]]:
    if not g.loadout_bridge.install(sector, slot, pair[0], pair[1]):
     failures += 1
     continue
    g.loadout[sector][slot] = pair[0]
    g._turret_health[key] = 80.0
    g._sector = sector
    g._slot = slot
    g._set_view(g.SECTOR_VIEWS[sector][slot])
    g._battle_state = "active"
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    g._input(right)
    if not g._sub_follow_active:
     print("FAIL takeover ", key, " ", pair[0])
     failures += 1
    var before: float = g._yaw
    g._input(motion)
    if is_equal_approx(before, g._yaw):
     print("FAIL motion ", key, " ", pair[0])
     failures += 1
    var ref: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2]
    var center := atan2(-ref.x, -ref.z)
    var limit: float = deg_to_rad(g.dorsal_yaw_limit_degrees if sector == "dorsal" else g.sub_yaw_limit_degrees)
    for sample in [[0.0, 0.0], [-limit, -deg_to_rad(g.sub_depression_limit_degrees)], [limit, -deg_to_rad(g.sub_depression_limit_degrees)], [0.0, deg_to_rad(g.sub_elevation_limit_degrees)]]:
     g._yaw = center + sample[0]
     g._pitch = sample[1]
     g._aim_sub_gun()
     g._apply_rotation()
     g._update_takeover_reticle()
     var adapter = g.loadout_bridge.slots[key].adapter
     adapter.sync_joints()
     var pose: Dictionary = adapter.muzzle_pose(0)
     var expected: Vector2 = g.camera.unproject_position(pose.position + pose.direction * g.takeover_reticle_distance)
     var cross: Control = g.get_node("Overlay/Crosshair")
     var error: float = (cross.position + cross.size * 0.5).distance_to(expected)
     max_error = maxf(max_error, error)
     var shots = g.get_node("TrialProjectiles")
     var n: int = shots.get_child_count()
     g._input(left)
     cases += 1
     if shots.get_child_count() != n + 1:
      print("FAIL input shot ", key, " ", pair[0], " ", sample)
      failures += 1
      continue
     var shot = shots.get_child(n)
     if shot.global_position.distance_to(pose.position) > 0.001 or shot.direction.dot(pose.direction) < 0.9999 or error > 0.01:
      print("FAIL aim alignment ", key, " ", pair[0], " ", sample, " error=", error)
      failures += 1
     shots.remove_child(shot)
     shot.queue_free()
    g._input(right)
    if g._sub_follow_active:
     print("FAIL release ", key, " ", pair[0])
     failures += 1
    var released_forward: Vector3 = -g.camera.global_basis.z
    var expected_forward: Vector3 = -Basis.from_euler(Vector3(g._pitch, g._yaw, 0)).z
    if released_forward.dot(expected_forward) < 0.9999:
     print("FAIL release camera retains takeover tilt ", key, " ", pair[0])
     failures += 1
 print("OVERHEAD_INPUT_SHOTS cases=", cases, " max_reticle_error_px=", max_error, " failures=", failures)
 Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
 g.queue_free()
 await process_frame
 quit(1 if failures else 0)
