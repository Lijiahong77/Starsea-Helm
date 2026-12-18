extends SceneTree
## Direct entry at wave seven, normal combat and default equipment. QA chooses
## a witnessed object and when to look, never its position, flight or firing time.
const WATCH=preload("res://features/voyage/contact_watch.gd")
var g
var child
var carrier
var friendly:=0
var hostile:=0
var released:=0
var folder:String
var pick_child:=false
var newborn:=false
func tap(k:Key):
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;root.push_input(e,true);e.pressed=false;root.push_input(e,true)
func pos(cam:Camera3D,obj:Node3D)->Vector2:
	return cam.unproject_position(obj.global_position)/cam.get_viewport().get_visible_rect().size
func inside(cam:Camera3D,obj:Node3D)->bool:
	return cam.is_position_in_frustum(obj.global_position)
func snap(i:int):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(folder+"/%03d.jpg"%i,0.96)!=OK:push_error("capture failed")
func _initialize():run.call_deferred()
func run():
	pick_child="--child" in OS.get_cmdline_user_args();folder="res://evidence/seat-reacquire/"+("child" if pick_child else "carrier")
	newborn="--newborn" in OS.get_cmdline_user_args()
	if newborn:folder+="-newborn"
	if "--review" in OS.get_cmdline_user_args():folder+="-review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
	g.progression.wave_index=6
	g.enemy_factory.drone_spawned.connect(func(e):child=e;released+=1)
	g.enemy_factory.projectile_spawned.connect(func(_p,_e):hostile+=1)
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(_p):friendly+=1)
	tap(KEY_SPACE)
	for e in g.get_node("Interceptors").get_children():
		if e.get_meta("enemy_kind","")=="drone_carrier":carrier=e
	if carrier==null or not g.trial_auto_enabled:quit(1);return
	print("START wave=",g._wave_index," total=",g._enemy_total," native auto=",g.trial_auto_enabled)
	var subject:Node3D;var side:String;var feed:SubViewport;var chosen:=-1;var id:=0;var switched:=false;var in_frame:=0
	var recovery_attempted:=false;var recovered:=false
	for tick in 3600:
		await process_frame
		if chosen<0:
			subject=child if pick_child and is_instance_valid(child) else (carrier if not pick_child and is_instance_valid(carrier) else null)
			if not is_instance_valid(subject):continue
			side=WATCH.bearing(g.get_node("Ship").to_local(subject.global_position)-Vector3(0,0,7))
			if tick%120==0:print("LOOK ",tick," ",side," ",subject.global_position)
			if newborn and pick_child:
				print("NEWBORN true bearing=",side," release=",released)
				side="左舷" if g.get_node("Ship").to_local(subject.global_position).x<0 else "右舷"
			elif tick<30 or side not in ["左舷","右舷"]:continue
			feed=g.get_node("LiveFeeds/FeedPort" if side=="左舷" else "LiveFeeds/FeedStarboard")
			if not newborn and not inside(feed.get_camera_3d(),subject):continue
			chosen=tick;id=subject.get_instance_id()
			# A normal bridge look at the aircraft. One input, no tracking or aim assist.
			var dir:Vector3=(subject.global_position-g.camera.global_position).normalized()
			var m:=InputEventMouseMotion.new();m.relative=Vector2(wrapf(g._yaw-atan2(-dir.x,-dir.z),-PI,PI),g._pitch-asin(dir.y))/g.MOUSE_SENSITIVITY;root.push_input(m,true)
			print("ACQUIRE ",tick," ID=",id," side=",side," screen=",pos(g.camera,subject)," feed=",pos(feed.get_camera_3d(),subject)," mouse_mode=",Input.mouse_mode)
		var age:=tick-chosen
		if not is_instance_valid(subject) or subject.is_queued_for_deletion():print("END target gone age=",age);break
		if age==24:
			print("PRE ",pos(g.camera,subject)," feed=",pos(feed.get_camera_3d(),subject));tap(KEY_2 if side=="左舷" else KEY_3);switched=g._view_index in [1,2]
		if age>=24 and inside(g.camera,subject):in_frame+=1
		if newborn and age>=48 and not recovery_attempted and not inside(g.camera,subject):
			# Confirm ordinary mouse-look can recover a contact outside a neutral side view.
			var motion:=InputEventMouseMotion.new();motion.relative.x=(1 if side=="左舷" else -1)*deg_to_rad(24)/g.MOUSE_SENSITIVITY
			recovery_attempted=true;root.push_input(motion,true);recovered=inside(g.camera,subject);print("LOOK_FORWARD age=",age," recovered=",recovered," xy=",pos(g.camera,subject))
		if age in [24,30,54,84]:print("POST ",age," id=",subject.get_instance_id()," in=",inside(g.camera,subject)," xy=",pos(g.camera,subject)," readout=",g._sector_readout.contacts.text)
		if age%3==0:await snap(int(age/3))
		if age==96:break
	var ok:bool=switched and chosen>=0 and friendly>0 and hostile>0 and not g._main_control and in_frame>0 and is_instance_valid(subject) and subject.get_instance_id()==id and (not recovery_attempted or recovered)
	print("RESULT tick=",chosen," switched=",switched," subject=",id," projected_ticks=",in_frame," friendly=",friendly," hostile=",hostile," spawned=",released," same=",is_instance_valid(subject) and subject.get_instance_id()==id)
	print("NATURAL_SEAT ","PASS" if ok else "FAIL");quit(0 if ok else 1)
