extends SceneTree
## An ordinary first wave under automatic fire. Scripted runs cannot use the
## player slot. An explicit QA token also exercises station-save presentation.
var failures:=0
var g
func _initialize(): run.call_deferred()
func ck(ok:bool,label_:String):
	print("PASS " if ok else "FAIL ", label_)
	if not ok:failures+=1
func snap(id:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var out:=OS.get_environment("SURFACE_QA_OUT");if out.is_empty():out="res://evidence"
	ck(root.get_texture().get_image().save_jpg(out.path_join("surface-"+id+".jpg"),0.91)==OK,"capture "+id)
func tap(k:Key):
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;root.push_input(e,true);e.pressed=false;root.push_input(e,true)
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
	var c=g.station_cues
	var eye:Camera3D=g.camera
	var start:=eye.global_position
	var rigid:Transform3D=g.get_node("Ship").global_transform.affine_inverse()*eye.global_transform
	var feeds:Dictionary={}
	for vp in g.get_node("LiveFeeds").get_children():feeds[vp.get_camera_3d()]=vp.get_camera_3d().global_position
	tap(KEY_SPACE)
	for tick in 6000:
		await physics_frame
		if g.voyage_phase=="cruise" and g.progression.crisis_cleared==1:break
	ck(g.voyage_phase=="cruise" and c._planet.is_visible_in_tree(),"natural clear: planet above the bow")
	for i in 14:await physics_frame
	await snap("1-orbit")
	for i in 600:
		await physics_frame
		if g.voyage_phase=="approach":break
	var fixed:Vector3=c._port.sign_plate.global_position
	ck(c._port.layout.get_child_count()==75 and c._port.sign_plate.get_parent().name=="SIGN_FACE" and c._port.sign_plate.text.contains("引潮"),"production C layout / live station sign")
	ck(c._port.approach_dock.is_visible_in_tree() and c._port.approach_dock.global_position.is_equal_approx(c._port.layout.global_position),"one approach workcell at runway origin")
	ck(c._berth.visible and eye.global_position.y>start.y+20,"ship begins above a fixed ground port")
	for i in 14:await physics_frame # Allow the staggered four monitor refreshes.
	await snap("2-entry")
	for i in 115:await physics_frame
	var offset:=eye.global_position-start
	ck(offset.y>1 and offset.y<44 and offset.z>1 and c._port.sign_plate.global_position.distance_to(fixed)<0.001,"descending and advancing relative to the fixed tower")
	ck((g.get_node("Ship").global_transform.affine_inverse()*eye.global_transform).is_equal_approx(rigid),"cabin eye stays on ship")
	for f:Camera3D in feeds:ck(f.global_position.distance_to(feeds[f]+offset)<0.001,"moving monitor: "+str(f.get_parent().name))
	await snap("3-final")
	for i in 600:
		await physics_frame
		if g.voyage_phase=="docked":break
	for i in 72:await physics_frame
	ck(g.voyage_phase=="docked" and eye.global_position.distance_to(start)<0.001 and c._port.sign_plate.global_position.distance_to(fixed)<0.001 and not c._port.approach_dock.is_visible_in_tree() and g.dock_console.is_visible_in_tree(),"landed; approach rig yields to interactive dock, no automatic wave")
	ck(c._port.work_lamps.size()==4 and c._port.work_lamps[0].visible==c.service_required,"service hall indicators follow actual damage")
	for key in g.last_damage_report:
		var row:Dictionary=g.last_damage_report[key]
		if row.status in ["damaged","lost"]:ck(g._turret_health[key]==row.start_hp and row.end_hp<row.start_hp,"repaired at this stop; damage record preserved: "+str(key))
	await snap("4-landed")
	tap(KEY_B);ck(g.dock_console.page=="rack" and not g._refit.visible,"new fitting console accessible without a second overlay");tap(KEY_ESCAPE)
	tap(KEY_SPACE);ck(g.voyage_phase=="battle" and not c._berth.visible and not c._planet.visible and c._world_env.environment==c._space,"manual departure restores combat sky and coordinates")
	print("SURFACE_APPROACH failures=",failures);quit(failures)
