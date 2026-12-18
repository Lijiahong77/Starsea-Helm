extends SceneTree
## Real UI and production voyage. Use --station-checkpoint-test=... only.
## Default clears three ordinary waves via automation. --short clears via damage API for capture.
var g
var ui
var failures:=0
var outgoing:=0
var compact:=false
func _initialize():run.call_deferred()
func ck(value:bool,label_:String)->bool:
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label_);return value
func tap(k:Key):
	for down in [true,false]:
		var event:=InputEventKey.new();event.keycode=k;event.pressed=down;root.push_input(event,true)
func click_point(at:Vector2):
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for down in [true,false]:
		var b:=InputEventMouseButton.new();b.position=at;b.global_position=at;b.button_index=MOUSE_BUTTON_LEFT;b.pressed=down;root.push_input(b,true)
func click(id:String)->bool:
	var btn:=ui.find_child(id,true,false) as Button
	if not ck(btn!=null and btn.is_visible_in_tree() and not btn.disabled,"usable GUI button "+id):return false
	click_point(btn.get_global_rect().get_center());return true
func drag_world(at:Vector2,delta:Vector2):
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.position=at;press.global_position=at;press.pressed=true;root.push_input(press,true)
	var m:=InputEventMouseMotion.new();m.position=at+delta;m.global_position=m.position;m.relative=delta;m.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(m,true)
	press=press.duplicate();press.position=m.position;press.global_position=m.position;press.pressed=false;root.push_input(press,true)
func frame(label_:String):
	if DisplayServer.get_name()=="headless" or OS.get_environment("DOCK_EVIDENCE").is_empty():return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg(OS.get_environment("DOCK_EVIDENCE").path_join(label_+".jpg"),0.9)==OK,"rendered "+label_)
func wait_dock(wave:int)->bool:
	if compact:
		for e in g.get_node("Interceptors").get_children():e.take_trial_damage(999999)
		tap(KEY_SPACE);tap(KEY_SPACE)
	for tick in 9000:
		await physics_frame
		if g.voyage_phase in ["docked","defeat"]:break
	return ck(g.voyage_phase=="docked" and g.progression.crisis_cleared==wave and ui.is_visible_in_tree() and not g._refit.visible,"arrived at real berth %d, only new console visible"%wave)
func has_visible_asset(path:String)->bool:
	for node:Node3D in ui.stage.find_children("*","Node3D",true,false):
		if node.scene_file_path==path and node.is_visible_in_tree():return true
	return false
func run():
	compact="--short" in OS.get_cmdline_user_args();change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;await process_frame;g=current_scene;ui=g.dock_console
	if not ck(g.checkpoint.path.contains("station-checkpoint-tests"),"isolated save"):quit(1);return
	tap(KEY_SPACE)
	for wave in [1,2,3]:
		if not await wait_dock(wave):quit(1);return
		if wave<3:
			var before:Dictionary=g.progression.loadout().duplicate();await process_frame
			click("Depart");ck(g.voyage_phase=="battle" and before==g.progression.loadout(),"direct departure unchanged");continue
	for i in 15:await process_frame
	ck(has_visible_asset("res://service_port_c_v01/dock/crane_assembly.glb") and has_visible_asset("res://service_port_c_v01/dock/rotary_deck.glb") and not g.station_cues._port.approach_dock.is_visible_in_tree(),"C crane and turntable, no approach double draw")
	await frame("01-berth")
	click("WorkLog");ck(ui.page=="log","receipt opt-in");tap(KEY_ESCAPE);tap(KEY_B);await process_frame
	var yaw:float=ui.stage._table.rotation.y
	drag_world(Vector2(400,290),Vector2(78,12));await process_frame
	ck(absf(angle_difference(yaw,ui.stage._table.rotation.y))>0.35 and ui.page=="rack" and ui.selected=="","drag rotates ship without selecting a socket")
	var picked:=""
	for key:String in ui.SLOTS:
		var xy:Vector2=ui.stage.marker_position(key)
		if Rect2(24,100,900,470).has_point(xy) and ui.stage.pick_slot(xy)==key:
			click_point(xy);picked=key;break
	ck(not picked.is_empty() and ui.page=="fit" and ui.selected==picked,"world click opens the actual visible socket from overview: "+picked)
	tap(KEY_ESCAPE);tap(KEY_B);await process_frame
	click("Slot_starboard_1");ck(ui.selected=="starboard_1","right socket by list");
	for i in 90:await process_frame
	var at:Vector2=ui.stage.marker_position("starboard_1");print("FOCUS_POINT ",at);ck(ui.stage.pick_slot(at)=="starboard_1","3D pick matches list after focus")
	click_point(at);ck(ui.selected=="starboard_1" and ui.page=="fit","physical slot click keeps same target")
	await process_frame;click("Option_rapid");ck(g.loadout.starboard[1]=="" and ui.candidate=="rapid","preview not equipped");await frame("02-preview")
	tap(KEY_ESCAPE);ck(g.loadout.starboard[1]=="" and ui.page=="berth","cancel changes nothing");tap(KEY_B);await process_frame;click("Slot_starboard_1");await process_frame;click("Option_point_defense");await process_frame;click("Install")
	for i in 720:
		await process_frame
		if not ui.busy:break
	ck(not ui.busy and g.loadout.starboard[1]=="point_defense","actual old gun present for second exchange");await process_frame;click("Option_rapid");await process_frame;click("Install");ck(ui.busy,"operation begins");tap(KEY_SPACE);ck(g.voyage_phase=="docked","space cannot launch during operation")
	var lifted:=false;var lower_seen:=false
	for i in 720:
		await process_frame
		var row:Dictionary=ui.stage._mounts.starboard_1
		if not lifted and g.loadout.starboard[1]=="point_defense" and row.gun.is_visible_in_tree() and row.gun.global_position.y>row.seat.global_position.y+1.0:
			lifted=true;await frame("03-hoist")
		if not lower_seen and g.loadout.starboard[1]=="rapid" and row.gun.is_visible_in_tree() and row.gun.global_position.y>row.seat.global_position.y+0.5:
			lower_seen=true;await frame("03b-lower")
		if not ui.busy:break
	ck(lifted and lower_seen,"old point-defense lifts and actual new rapid descends before seating")
	ck(not ui.busy and g.loadout.starboard[1]=="rapid","installed only at chosen socket");ck(g.checkpoint.read_station().slots.starboard2=="gatling","new equipment on disk");await frame("04-installed")
	reload_current_scene();await scene_changed;await process_frame;g=current_scene;ui=g.dock_console;tap(KEY_F9);await process_frame
	ck(ui.visible and g.voyage_phase=="docked" and g.loadout.starboard[1]=="rapid" and g.progression.crisis_cleared==3,"reload same dock and fit, no double reward")
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(sh):
		if "auto_source" in sh and sh.auto_source=="starboard_1":outgoing+=1)
	tap(KEY_SPACE)
	for i in 900:
		await physics_frame
		if outgoing>0:break
	ck(outgoing>0 and not ui.visible and g.get_viewport().get_camera_3d()==g.camera,"next battle: right second socket physically fired, bridge camera restored")
	print("DOCK_E2E failures=",failures," right_rounds=",outgoing," accelerated_clear=",compact);quit(failures)
