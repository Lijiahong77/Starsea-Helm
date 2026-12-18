extends SceneTree
## Fixed start, production movement and registration. No camera move or child teleport.
const DT:=1.0/60.0
var game
var carrier
var drone
var released:=0
var failed:=0
var first_tick:=-1
var baseline:=false
var film:=false
func ck(ok:bool, what:String):
	print("PASS " if ok else "FAIL ",what);if not ok:failed+=1
func _initialize():go.call_deferred()
func launched(child):
	drone=child;released+=1
	ck(game._alive.has(child.get_instance_id()),"released child registered normally")
func body(child)->MeshInstance3D:
	return child.visual.find_children("*","MeshInstance3D",true,false)[0]
func go():
	baseline="--before" in OS.get_cmdline_user_args();film=DisplayServer.get_name()!="headless"
	var folder:="res://evidence/drone-departure/"+("before" if baseline else "after")
	if film:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	game=current_scene;game.trial_auto_enabled=false;game.progression.wave_index=6;game._start_trial_battle()
	for actor in game.get_node("Interceptors").get_children():
		actor.set_physics_process(false)
		if actor.get_meta("enemy_kind")=="drone_carrier":carrier=actor
	if not is_instance_valid(carrier):quit(1);return
	game.enemy_factory.drone_spawned.connect(launched)
	carrier.global_position=Vector3(80,9,7)
	var k:=InputEventKey.new();k.keycode=KEY_3;k.pressed=true;root.push_input(k,true);k.pressed=false;root.push_input(k,true)
	for i in 30:await process_frame
	for i in 180:
		carrier._physics_process(DT)
		if released==1 and first_tick==-1:
			first_tick=i
			var exit_port=carrier.find_child("Drone_Release_L",true,false)
			ck(exit_port.global_position.distance_to(drone.global_position)<0.001 and not carrier._bay_lamps[0].visible,"real exit and door lamps off")
			if not baseline:ck(body(drone).material_overlay!=null,"child lights on at physical release")
		await process_frame
		if is_instance_valid(drone) and (i-first_tick) in [0,18,42,60,90]:
			var xy:Vector2=game.camera.unproject_position(drone.global_position)/root.get_visible_rect().size
			print("TRACK ",i," ",drone.global_position," screen=",xy)
			if i-first_tick==90 and not baseline:ck(body(drone).material_overlay==null and drone.hp>0,"paint restored while child still flying")
		if film and i%3==0:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(folder+"/%03d.jpg"%int(i/3),0.97)!=OK:failed+=1
	ck(first_tick>=0 and released==1,"one moving release in measured interval")
	if not baseline and is_instance_valid(drone):
		# Opposite exit: parent destruction cannot turn off an already launched child.
		for i in 1300:
			carrier._physics_process(DT)
			if released==2:break
		ck(released==2 and body(drone).material_overlay!=null,"opposite exit starts its own cue")
		carrier.take_trial_damage(99999);await process_frame
		ck(is_instance_valid(drone) and body(drone).material_overlay!=null,"child owns cue after carrier destruction")
		var ref=weakref(body(drone));drone.take_trial_damage(99999)
		for i in 120:await process_frame
		ck(ref.get_ref()==null,"early child loss leaves no lit mesh")
	print("DRONE_DEPARTURE failures=",failed);quit(failed)
