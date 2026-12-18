extends SceneTree
const DT := 1.0/60.0
var failures := 0
var carrier
var game
var released: Array = []
var leaves: Array[Node3D] = []
var closed: Array[Vector3] = []
func check(ok: bool, text: String):
	print("PASS " if ok else "FAIL ",text)
	if not ok: failures+=1
func _initialize(): run.call_deferred()
func leaf_x(i: int) -> float: return carrier.visual.to_local(leaves[i].global_position).x - closed[i].x
func on_drone(drone):
	var side:=released.size()%2
	var port:Node3D=carrier.find_child("Drone_Release_"+("L" if side==0 else "R"),true,false)
	var gap:float=leaf_x(2*side+1)-leaf_x(2*side)
	check(gap>2.246, "active leaves clear full-width 2.246m drone; opened gap delta="+str(gap))
	check(drone.global_position.distance_to(port.global_position)<0.001 and drone.visual.global_basis.z.normalized().dot(port.global_basis.z.normalized())>0.999, "registered at active forward exit, inherits orientation")
	check(drone.visual.get_node("ArtV01").scene_file_path.ends_with("/enemy_drone.glb") and drone.global_basis.get_scale().is_equal_approx(Vector3.ONE),"independent 1:1 drone")
	check(port.global_basis.z.normalized().dot(carrier.visual.global_basis.z.normalized())>0.999,"forward not lateral")
	var width:float=0.0
	var mesh:MeshInstance3D=drone.visual.find_children("*","MeshInstance3D",true,false)[0]
	var aabb:=mesh.global_transform*mesh.get_aabb()
	var z_min:=INF
	var x_low:=INF
	var x_high:=-INF
	for n in mesh.mesh.get_surface_count():
		for v in mesh.mesh.surface_get_arrays(n)[Mesh.ARRAY_VERTEX]:
			var pt:Vector3=carrier.visual.to_local(mesh.to_global(v))
			z_min=minf(z_min,pt.z);x_low=minf(x_low,pt.x);x_high=maxf(x_high,pt.x)
	width=x_high-x_low
	print("DRONE side=",side," width=",width," aftZ=",z_min," heading=",drone._heading," worldAABB=",aabb)
	check(absf(width-2.246)<0.005 and z_min>5.86,"measured actual child width / aft clears carrier's forward bay lip")
	drone.set_physics_process(false)
	released.append(drone)
func run():
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(game)
	game.trial_auto_enabled=false;game.progression.wave_index=6;game._start_trial_battle()
	for e in game.get_node("Interceptors").get_children():
		e.set_physics_process(false)
		if e.get_meta("enemy_kind")=="drone_carrier":carrier=e
	if carrier==null: quit(2);return
	for key in ["左库门_A","左库门_B","右库门_A","右库门_B"]:
		var leaf:=carrier.find_child("*"+key,true,false) as Node3D
		if leaf==null: print("FAIL missing real leaf ",key);quit(1);return
		leaves.append(leaf);closed.append(carrier.visual.to_local(leaf.global_position))
	game.enemy_factory.drone_spawned.connect(on_drone)
	carrier.global_position=Vector3(64,9,7)
	for key in game._turret_health:
		if key not in ["main","starboard_0"]:game._turret_health[key]=0.0
	for i in 35:carrier._physics_process(DT)
	check(leaf_x(0)<-0.15 and leaf_x(1)>0.15 and absf(leaf_x(2))+absf(leaf_x(3))<0.001,"left leaves slide, right leaves stay closed")
	game.enemy_factory._on_support_attack(carrier)
	check(released.is_empty(),"early emission rejected")
	game._apply_enemy_damage("starboard_0",1000.0);carrier._physics_process(DT)
	var settled:=true
	for i in 4:settled=settled and absf(leaf_x(i))<0.001
	check(settled and released.is_empty() and not carrier.bay_is_opening(),"loss of actual covering mount resets all four leaves without spawning")
	for i in 4000:
		carrier._physics_process(DT)
		if released.size()==2:break
	check(released.size()==2,"left and right both complete after re-entry")
	var prev:=released.size()
	for i in 2000:
		carrier._physics_process(DT)
		if carrier.bay_is_opening():break
	carrier.take_trial_damage(99999);game.enemy_factory._on_support_attack(carrier)
	check(released.size()==prev and not carrier.bay_is_opening(),"death cancels next window")
	game.free();await process_frame
	print("BAY_V01 failures=",failures);quit(failures)
