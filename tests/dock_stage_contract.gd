extends SceneTree
## Controlled docking + actual ship and adapters. -- <directory> saves stage-only frames.
var failures := 0
var g
var stage
const HIDDEN := Vector2(-9999, -9999)
func _initialize(): _run.call_deferred()
func check(ok: bool, message: String):
 if not ok: failures += 1; push_error(message)
func capture(id: String):
 if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty(): return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0].path_join(id + ".jpg"), 0.95) == OK, "capture " + id)
func _run():
 var path := "res://features/voyage/dock_stage.gd"
 if not ResourceLoader.exists(path): print("FAIL: missing dock stage"); quit(1); return
 g = load("res://features/gameplay/playable.tscn").instantiate(); root.add_child(g)
 var original: Camera3D = root.get_camera_3d()
 var pose: Transform3D = g.get_node("Ship").global_transform
 g.station_cues.set_phase("docked", 1)
 g.get_node("Overlay").hide()
 stage = load(path).new(); g.add_child(stage); stage.setup(g); stage.enter()
 check(root.get_camera_3d() != original, "dock camera not current")
 await process_frame; await capture("01-overview")
 stage.set_reduced_motion(true)
 for key in ["main", "port_0", "port_1", "starboard_0", "starboard_1", "dorsal_0", "dorsal_1"]:
  stage.focus_slot(key); await process_frame
  var at: Vector2 = stage.marker_position(key); print("mount ", key, " ", at)
  check(at != HIDDEN and stage.pick_slot(at) == key, "visible selection " + key)
  if key == "starboard_1":
   check(stage.marker_position("port_1") == HIDDEN, "far side pick")
   await capture("02-starboard-empty")
 stage.focus_slot("starboard_1"); stage.preview_slot("starboard_1", "rapid")
 check(g.loadout_bridge.slots.starboard_1.adapter.model == null, "preview changed actual slot")
 await capture("03-preview"); stage.preview_slot("starboard_1", "")
 var calls := [0]
 var fit := func() -> bool:
  calls[0] += 1
  return g.loadout_bridge.install("starboard", 1, "rapid", "gatling")
 var ok: bool = await stage.run_install("starboard_1", fit)
 check(ok and calls[0] == 1 and g.loadout_bridge.slots.starboard_1.adapter.model_id == "rapid", "empty fit")
 await capture("04-installed")
 stage.set_reduced_motion(false)
 var reject := func() -> bool:
  calls[0] += 1
  var visual: Node3D = stage._mounts.starboard_1.gun
  check(visual.is_visible_in_tree() and visual.get_parent() == stage._crane.grip and is_equal_approx(stage._work_frame,56) and visual.global_position.y-stage._mounts.starboard_1.seat.global_position.y > 3, "old visual must be visibly carried clear at F56 commit")
  capture("06-right-second-F056")
  return false
 create_timer(1.38).timeout.connect(capture.bind("05-work-in-progress"))
 ok = await stage.run_install("starboard_1", reject)
 check(not ok and calls[0] == 2 and g.loadout_bridge.slots.starboard_1.adapter.model_id == "rapid", "failed commit must preserve fit")
 create_timer(0.10).timeout.connect(stage.skip_install)
 var remove := func() -> bool:
  calls[0] += 1; return g.loadout_bridge.uninstall("starboard", 1)
 ok = await stage.run_install("starboard_1", remove)
 check(ok and calls[0] == 3 and g.loadout_bridge.slots.starboard_1.adapter.model == null, "skip/uninstall")
 check(g.get_node("Ship").global_transform.is_equal_approx(pose), "combat root moved")
 original.make_current(); g._set_view(0); await process_frame; await process_frame
 check(root.get_camera_3d() != original, "dock camera lost")
 stage.leave(); check(root.get_camera_3d() == original, "camera not restored")
 print("DOCK_STAGE failures=", failures); g.queue_free(); await process_frame; quit(1 if failures else 0)
