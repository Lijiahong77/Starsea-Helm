extends SceneTree
## Stationary target fixtures, normal cameras/HUD, no movement of ship or mounts.
## Controlled samples advance only the observed round(s) by exact production ticks.
var g
var out: String
var errors:=0
func _initialize(): run.call_deferred()
func ck(ok:bool,msg:String):
	if not ok:errors+=1;print("FAIL ",msg)
func button(which:MouseButton,down:bool):
	var e:=InputEventMouseButton.new();e.button_index=which;e.pressed=down;root.push_input(e,true)
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
func capture(label:String,feed:String):
	# Clocked production feeds may legitimately display an older frame; never force refresh.
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg(out+label+".jpg",.97)==OK,"save "+label)
	var v:SubViewport=g.get_node("LiveFeeds/"+feed)
	ck(v.get_texture().get_image().save_png(out+label+"-feed.png")==OK,"feed "+label)
# Measure the foremost rim vertices themselves, not a second muzzle marker.
func art_lip(a,id:String,m:Node3D,axis:Vector3)->Dictionary:
	var names:={"rapid":"右下端 · 拉丝八面外壳","anti_air":"右 · 八角长端装饰壳"}
	var cap:MeshInstance3D=g.main_pitch.find_child("短宽端环 · 封闭暗面",true,false) if id=="standard" else a.model.find_child(names[id],true,false)
	var xf:=m.global_transform.affine_inverse()*cap.global_transform
	var forward:=m.global_basis.inverse()*axis;var depth:=-INF;var rim:=PackedVector3Array()
	for v in cap.mesh.get_faces():
		var q:=xf*v;rim.append(q);depth=maxf(depth,q.dot(forward))
	var lo:=Vector3(INF,INF,INF);var hi:=-lo;var best:=Vector3.ZERO
	for v in rim:
		if v.dot(forward)>depth-.0008:lo=lo.min(v);hi=hi.max(v)
	for k in range(0,rim.size(),3):
		if minf(rim[k].dot(forward),minf(rim[k+1].dot(forward),rim[k+2].dot(forward))) < depth-.0008:continue
		var normal:=(rim[k+1]-rim[k]).cross(rim[k+2]-rim[k]);if normal.length_squared()>best.length_squared():best=normal
	return {"offset_m":m.to_global((lo+hi)*.5).distance_to(m.global_position),"normal_dot":absf((m.global_basis*best).normalized().dot(axis))}
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-output="):out=arg.trim_prefix("--shot-output=")+"/"
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(1);return
	for id in ["standard","rapid","anti_air"]:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
		g.trial_auto_enabled=false;g.progression.crisis_cleared=10
		var main:bool=id=="standard";var feed:="FeedFore" if main else "FeedPort"
		if not main:g._equip_model("port",0,id)
		key(KEY_SPACE);g._remove_enemies()
		if not main:key(KEY_2)
		button(MOUSE_BUTTON_RIGHT,true);button(MOUSE_BUTTON_RIGHT,false)
		if not g._main_control:ck(false,"takeover");quit(1);return
		var motion:=InputEventMouseMotion.new();motion.relative=Vector2(0,-deg_to_rad(10.0)/g.MOUSE_SENSITIVITY);root.push_input(motion,true)
		for i in 25:await process_frame
		var pool:Node=g.get_node("TrialProjectiles");var auto:Node=g.get_node("TrialAutoTurrets")
		var a=g.loadout_bridge.slots.port_0.adapter
		var muzzle:Node3D=g.main_muzzle if main else a.muzzles[0]
		var tdir:Vector3=muzzle.global_basis.y.normalized() if main else -muzzle.global_basis.z.normalized()
		var targets:Array=[]
		for lateral in [0,15,-16]:
			var pos:Vector3=muzzle.global_position+tdir*70+tdir.cross(Vector3.UP).normalized()*lateral
			if not g._spawn_wave_member("interceptor",pos,1.0,"",""):quit(1);return
			var e=g.get_node("Interceptors").get_child(-1);e.set_physics_process(false);targets.append(e)
		for mode in ["first","repeat","auto","retarget"]:
			var label:String=id+"-"+mode
			if mode=="repeat":
				while not g._manual_ready("main" if main else "port_0"):await physics_frame
			if mode=="auto":button(MOUSE_BUTTON_RIGHT,true);button(MOUSE_BUTTON_RIGHT,false)
			var prior:Basis=muzzle.global_basis;await capture(label+"-pre",feed)
			if mode in ["first","repeat"]:button(MOUSE_BUTTON_LEFT,true);button(MOUSE_BUTTON_LEFT,false)
			else:
				if not auto._fire_at("main" if main else "port_0",targets[1 if mode=="auto" else 2]):ck(false,label+" auto");continue
			if not pool.get_child_count():ck(false,label+" missing");continue
			var shot=pool.get_child(-1);shot.set_physics_process(false)
			var axis:Vector3=muzzle.global_basis.y.normalized() if main else -muzzle.global_basis.z.normalized()
			var lip:=art_lip(a,id,muzzle,axis)
			ck(lip.offset_m<.003 and lip.normal_dot>.995,label+" independent visible rim center/axis")
			var pos0:Vector3=shot.global_position
			print("LAUNCH ",label," id=",shot.get_instance_id()," muzzle=",muzzle.global_position," axis=",axis," v0=",shot.direction*shot.speed," joint_yaw_pitch=",Vector2(g.main_yaw.rotation_degrees.y,g.main_pitch.rotation_degrees.x) if main else Vector2(a.yaw_joint.rotation_degrees.y,a.pitch_joint.rotation_degrees.x)," rim=",lip," muzzle_slew_deg=",rad_to_deg(prior.orthonormalized().get_rotation_quaternion().angle_to(muzzle.global_basis.orthonormalized().get_rotation_quaternion()))," locked=",is_instance_valid(shot.homing_target))
			ck(pos0.distance_to(muzzle.global_position)<.001 and axis.dot(shot.direction)>.9999,label+" origin / axis")
			if id=="anti_air" and is_instance_valid(shot.homing_target):shot.homing_target.global_position+=tdir.cross(Vector3.UP)*8
			for step in [0,1,2,3,4,5,6,7,8]:
				var prev:Vector3=shot.global_position
				if step:shot._physics_process(1./60.)
				var moved:Vector3=shot.global_position-prev
				var body:Node3D=shot.get_node_or_null("OutgoingTracer")
				if body!=null:ck((-body.global_basis.z.normalized()).dot(shot.direction)>.9999,label+" body axis")
				if step:ck(moved.normalized().dot(shot.direction)>.9999 and absf(moved.length()-shot.speed/60.)<.001,label+" physical step")
				if step in [0,1,2,8]:
					await capture(label+"-t"+str(step),feed)
					print("FRAME ",label," id=",shot.get_instance_id()," t=",step," p=",shot.global_position," step=",moved," screen=",g.camera.unproject_position(shot.global_position)," renderer_frame=",Engine.get_frames_drawn())
				if step==0:ck(shot.global_position.is_equal_approx(pos0),label+" first rendered frame not at world origin")
			shot.queue_free();await process_frame
	print("FIRST_FRAMES errors=",errors);quit(errors)
