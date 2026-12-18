extends SceneTree
## Default voyage cabin, not the F2 arena. Stationary targets and a local unlock
## fixture isolate sightlines; no camera offsets or modified projectile speeds.
const RANGE_M:=65.0
var fails:=0
func ck(ok:bool, msg:String):
	print("PASS " if ok else "FAIL ",msg);if not ok:fails+=1
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
func click(k:MouseButton,down:bool):
	var e:=InputEventMouseButton.new();e.button_index=k;e.pressed=down;root.push_input(e,true)
func shot(g, id:String, tag:String):
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg("res://evidence/special-view-"+id+"-"+tag+".jpg",0.97)==OK,"captured "+id+" "+tag)
func _initialize():run.call_deferred()
func run():
	for id in ["rapid","area","anti_air","beam"]:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
		var g=current_scene;g.progression.crisis_cleared=10;g.trial_auto_enabled=false
		if id=="beam":ck(g.equip_main_variant(id),"main equipped")
		else:g._equip_model("port",0,id);ck(g.loadout.port[0]==id,"side equipped "+id)
		key(KEY_SPACE);g._remove_enemies();if id!="beam":key(KEY_2)
		click(MOUSE_BUTTON_RIGHT,true);click(MOUSE_BUTTON_RIGHT,false)
		var move:=InputEventMouseMotion.new();move.relative=Vector2(0,-deg_to_rad(12.0)/g.MOUSE_SENSITIVITY);root.push_input(move,true)
		for i in 20:await process_frame
		var start:Vector3=g.main_muzzle.global_position;var dir:Vector3=g.main_muzzle.global_basis.y.normalized()
		if id!="beam":
			var adapter=g.loadout_bridge.slots.port_0.adapter;adapter.sync_joints();var pose:Dictionary=adapter.muzzle_pose(0);start=pose.position;dir=pose.direction
		var end:Vector3=start+dir*RANGE_M
		if not g._spawn_wave_member("interceptor",end,1.0,"",""):quit(1);return
		var enemy=g.get_node("Interceptors").get_child(-1);enemy.set_physics_process(false);var hp:float=enemy.hp
		var wing:Vector3=dir.cross(Vector3.UP).normalized();g._spawn_wave_member("interceptor",end+wing*7.0,1.0,"","");var other=g.get_node("Interceptors").get_child(-1);other.set_physics_process(false);var hp2:float=other.hp
		ck(g.camera.is_position_in_frustum(end) and g.get_node_or_null("BridgeInterior")!=null and g._main_control,"live cabin and manual seat, target projected")
		await shot(g,id,"idle");click(MOUSE_BUTTON_LEFT,true)
		var hit_tick:=-1
		for tick in 90:
			await process_frame
			if tick==4:await shot(g,id,"flight")
			if enemy.hp<hp and hit_tick<0:hit_tick=tick;await shot(g,id,"contact")
			if hit_tick>=0 and tick>=maxi(hit_tick+3,6):break
		click(MOUSE_BUTTON_LEFT,false)
		ck(hit_tick>=0 and ((other.hp<hp2)==(id=="area")),"damage direct / adjacent "+id)
		print("VIEW ",id," range=",start.distance_to(end)," screen=",g.camera.unproject_position(end)/root.get_visible_rect().size," contact_tick=",hit_tick," hp=",enemy.hp," adjacent=",other.hp)
	print("SPECIAL_VIEW failures=",fails);quit(fails)
