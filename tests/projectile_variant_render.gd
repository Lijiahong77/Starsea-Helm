extends SceneTree
## Each frame is an actual player camera; -portrait is a secondary diagnostic camera.
var out:String
var fails:=0
func _initialize():run.call_deferred()
func ck(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label);if not ok:fails+=1
func key(k:Key):
	for d in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=d;root.push_input(e,true)
func click(k:MouseButton,d:bool):
	var e:=InputEventMouseButton.new();e.button_index=k;e.pressed=d;root.push_input(e,true)
func save_frame(label:String):
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(out+label+".jpg",.97)!=OK:fails+=1
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-output="):out=arg.trim_prefix("--shot-output=")+"/"
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(1);return
	var ids:Array=["standard","point_defense","rapid","heavy","spread","area","interference","anti_air","starburst","beam"]
	if "--beam-only" in OS.get_cmdline_user_args():ids=["beam"]
	for id:String in ids:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
		var g=current_scene;g.progression.crisis_cleared=10;g.trial_auto_enabled=false
		var main:=id in ["standard","starburst","beam"]
		if id=="spread":ck(g.loadout_bridge.install("port",0,id,id),"unreleased fan fixture only")
		elif not main:g._equip_model("port",0,id);ck(g.loadout.port[0]==id,"equipped "+id)
		elif id!="standard":ck(g.equip_main_variant(id),"equipped "+id)
		key(KEY_SPACE);g._remove_enemies();if not main:key(KEY_2)
		click(MOUSE_BUTTON_RIGHT,true);click(MOUSE_BUTTON_RIGHT,false)
		var move:=InputEventMouseMotion.new();move.relative=Vector2(0,-deg_to_rad(10.)/g.MOUSE_SENSITIVITY);root.push_input(move,true)
		for i in 20:await process_frame
		var m:Node3D=g.main_muzzle if main else g.loadout_bridge.slots.port_0.adapter.muzzles[0]
		var axis:=m.global_basis.y.normalized() if main else -m.global_basis.z.normalized()
		var side:=axis.cross(Vector3.UP).normalized();var end:=m.global_position+axis*64.
		for pt in [end,end+side*6.]:
			if not g._spawn_wave_member("interceptor",pt,1.0,"",""):quit(1);return
			var target=g.get_node("Interceptors").get_child(-1);target.set_physics_process(false);target.hp=100.
		var targets=g.get_node("Interceptors").get_children();var pool=g.get_node("TrialProjectiles")
		await save_frame(id+"-pre");click(MOUSE_BUTTON_LEFT,true)
		if pool.get_child_count()==0:ck(false,id+" did not fire");quit(1);return
		var shot=pool.get_child(0);var vp:=SubViewport.new();vp.size=Vector2i(360,240);vp.world_3d=root.world_3d;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;g.add_child(vp)
		var cam:=Camera3D.new();vp.add_child(cam);cam.current=true;cam.fov=24
		var hit:=false
		for step in 100:
			if step==5 and id!="beam" and is_instance_valid(shot):
				var focus:Vector3=shot.global_position+shot.direction*shot.speed/60.
				cam.global_position=focus+side*5.+axis*1.3+Vector3.UP*.5;cam.look_at(focus)
				await save_frame(id+"-flight");vp.get_texture().get_image().save_png(out+id+"-portrait.png")
			elif id=="beam" and step in [1,6]:await save_frame(id+"-t"+str(step))
			else:await RenderingServer.frame_post_draw
			if targets[0].hp<100. and not hit:
				hit=true;ck(root.get_texture().get_image().save_jpg(out+id+"-contact.jpg",.97)==OK,"captured contact "+id)
			if hit and step>6:break
		click(MOUSE_BUTTON_LEFT,false)
		if id=="beam":
			ck(not g._alternate_main.has_beam() and g.find_child("BeamCutoff",true,false)!=null,"channel ends immediately, residual only at muzzle")
			await save_frame("beam-cutoff")
			for i in 16:await process_frame
			ck(g.find_child("BeamCutoff",true,false)==null,"cutoff gone")
		ck(hit,"actual contact "+id)
		if id!="spread":ck((targets[1].hp<100.)==(id in ["area","starburst"]),"neighbor damage rule "+id)
		print("CONTACT ",id," primary=",targets[0].hp," adjacent=",targets[1].hp)
	print("VARIANT_RENDER errors=",fails);quit(fails)
