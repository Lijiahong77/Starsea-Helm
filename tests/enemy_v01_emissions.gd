extends SceneTree
## Station geometry and target are controlled, but each flight, hit and projectile is production code.
class Coverage extends Node3D:
	func can_counter_from(_actor,_point):return true
	func counter_waypoints(_actor):return []
var target_pos:=Vector3.ZERO
var target_key:="main"
var shots:Array=[]
var impacts:=0
var jams:=0
var failures:=0
func target(_p, preferred):return {"key":target_key,"position":target_pos} if preferred in ["",target_key] else {}
func check(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize():run.call_deferred()
func run():
	var world:=Coverage.new();root.add_child(world)
	var factory=load("res://features/gameplay/factory.gd").new();factory.counter_fire=world;factory.target_provider=target;world.add_child(factory)
	factory.projectile_spawned.connect(func(p,_e):shots.append(p))
	factory.jammer_hit.connect(func(_k):jams+=1)
	factory.turret_hit.connect(func(_k,_v):impacts+=1)
	for kind in ["interceptor","bomber","drone","armored","jammer","drone_carrier"]:
		var enemy=factory.spawn_enemy(kind,Vector3(0,0,60),world);enemy.set_physics_process(false)
		var start:Vector3=enemy.global_position
		for i in 420:enemy._physics_process(1.0/60)
		check(enemy.global_position.distance_to(start)>1.0,kind+" moves through own flight")
		enemy.take_trial_damage(1.0,"test")
		check(enemy.hit_reaction.active,kind+" nonlethal physical damage reaction")
		enemy.apply_interference(1.0,0.8,0.7)
		check(enemy.interference_visual.is_visible_in_tree() and enemy.interference.remaining>0.0,kind+" interference visual on actor")
		if kind=="drone_carrier":enemy.free();continue
		enemy.global_position=Vector3(20,6,55);enemy._target_key=target_key
		enemy.visual.look_at(target_pos,Vector3.UP,true)
		var names={"interceptor":"Muzzle","drone":"Muzzle","bomber":"Bomber_Muzzle","armored":"Armored_Muzzle","jammer":"Jammer_Muzzle"}
		var port:Node3D=enemy.find_child(names[kind],true,false)
		if kind in ["bomber","armored"]:
			var lip_center:Vector3=Vector3(0,1.757,6.587) if kind=="bomber" else Vector3(0,2.687,9.706)
			var actual:Vector3=enemy.visual.get_node("ArtV01").to_local(port.global_position)
			check(actual.distance_to(lip_center)<0.04,kind+" origin centered on measured authored front rim")
		var n:=shots.size();var old_impacts:=impacts;var old_jams:=jams
		enemy.attack_requested.emit(enemy)
		check(shots.size()==n+1,kind+" actual emitter after aiming")
		if shots.size()>n:
			var shot=shots.back();shot.set_physics_process(false)
			check(port.global_position.distance_to(shot.global_position)<0.0001 and shot.direction.dot(port.global_basis.z.normalized())>0.99999,kind+" transformed visual port equals projectile pose")
			for i in 240:
				if shot.is_queued_for_deletion():break
				shot._physics_process(1.0/60)
			check(impacts-old_impacts==int(kind!="jammer") and jams-old_jams==int(kind=="jammer"),kind+" uncorrected round reaches target with expected payload")
		if kind=="armored":
			check(enemy.shield_hp==enemy.shield_max-1 and enemy.hp==enemy.max_hp,"shield absorbed instead of hull")
			var mesh:MeshInstance3D=enemy.visual.get_node("ArtV01").find_children("*","MeshInstance3D",true,false)[0]
			var max_ratio:=0.0
			for n_s in mesh.mesh.get_surface_count():
				for vertex in mesh.mesh.surface_get_arrays(n_s)[Mesh.ARRAY_VERTEX]:
					max_ratio=maxf(max_ratio,enemy.shield_visual.to_local(mesh.to_global(vertex)).length()/enemy.shield_visual.mesh.radius)
			print("SHIELD worst visual vertex / existing ellipsoid radius = ",max_ratio)
			check(max_ratio <= 0.995, "all B-shell vertices are inside the existing shield on the live aircraft")
		enemy.free()
	world.free();await process_frame
	print("EMISSIONS_V01 failures=",failures);quit(failures)
