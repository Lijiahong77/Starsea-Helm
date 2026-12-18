extends SceneTree
## Reproducible visual stress shot, default bridge camera and real factory. Only
## staging (positions, attack times and disabled autonomous repeat fire) is controlled.
const STEP:=1.0/60.0
var g
var carrier
var armor
var bomber
var child
var incoming:Array=[]
var friendly:Array=[]
var failed:=0
var overlap:=0
var chip:=0

var release_tick:=-1
func _initialize(): run.call_deferred()
func ck(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what);if not ok:failed+=1
func spawn(kind:String,pos:Vector3):
	if not g._spawn_wave_member(kind,pos,1.0,"","auto"):return null
	var e=g.get_node("Interceptors").get_children().back();e.set_physics_process(false);return e
func in_view(obj)->bool:
	return is_instance_valid(obj) and not obj.is_queued_for_deletion() and g.camera.is_position_in_frustum(obj.global_position)
func has_round(shots:Array,tag:String)->bool:
	for s in shots:
		if in_view(s) and s.has_node(tag):return true
	return false
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
	g._start_trial_battle();g._remove_enemies();g.get_node("TrialAutoTurrets").set_physics_process(false)
	carrier=spawn("drone_carrier",Vector3(14,13,-77));armor=spawn("armored",Vector3(25,13,-71));bomber=spawn("bomber",Vector3(-9,13,-56))
	if carrier==null or armor==null or bomber==null:quit(1);return
	carrier.global_position=Vector3(12,13,-76);armor.visual.rotation=Vector3(.08,.67,0)
	bomber._target_key="main";var port:Node3D=bomber.find_child("Bomber_Muzzle",true,false)
	for i in 4:
		var t:Dictionary=g._find_trial_target(bomber.global_position,"main")
		bomber.visual.look_at(bomber.visual.global_position+(t.position-port.global_position).normalized(),Vector3.UP,true)
	g.enemy_factory.drone_spawned.connect(func(e):child=e)
	g.enemy_factory.projectile_spawned.connect(func(s,_e):incoming.append(s))
	var film:=DisplayServer.get_name()!="headless";var folder:="res://evidence/mixed-feedback/"+("before" if "--before" in OS.get_cmdline_user_args() else "review")
	if film:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for i in 120:await process_frame
	var last_shield:float=armor.shield_hp
	var initial_mount_hp:float=g._turret_health.main
	var seen_open:=false
	for i in 168:
		carrier._physics_process(STEP)
		if carrier.bay_is_opening():seen_open=true
		if is_instance_valid(child) and release_tick<0:release_tick=i
		if i in [24,42,60,78,96,114]:
			if g.get_node("TrialAutoTurrets")._fire_at("main",armor):friendly.append(g.get_node("TrialProjectiles").get_children().back())
		if i in [48,72,96,120]:bomber.attack_requested.emit(bomber)
		await process_frame
		if last_shield>armor.shield_hp:chip+=1;last_shield=armor.shield_hp
		var raw=armor.shield_material.get_shader_parameter("pulse")
		var pulse:float=1.0 if raw==null else float(raw)
		if (carrier.bay_is_opening() or in_view(child)) and in_view(armor) and pulse<0.70 and has_round(friendly,"OutgoingTracer") and has_round(incoming,"IncomingDiamond"):
			overlap+=1
			if overlap==1 or overlap%10==0:print("SAME_FRAME ",i," shield=",last_shield," pulse=",pulse," child=",in_view(child))
		if film and i%3==0:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(folder+"/%03d.jpg"%int(i/3),0.96)!=OK:failed+=1
	ck(seen_open and release_tick>=0 and is_instance_valid(child),"opening then registered moving drone")
	ck(chip>0 and armor.hp==armor.max_hp,"shield chipped by actual shot, hull intact")
	ck(overlap>0,"shield wave, actual crossing rounds and release actor in same camera on same tick")
	ck(incoming.size()>0 and g._turret_health.main<initial_mount_hp,"factory incoming rounds hit the mount")
	print("MIX release=",release_tick," chip=",chip," outgoing=",friendly.size()," incoming=",incoming.size()," overlap=",overlap," main_hp=",g._turret_health.main)
	print("MIXED_FEEDBACK failures=",failed);quit(failed)
