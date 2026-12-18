extends SceneTree
## Real launch branches. The firing rig supplies the same model ID as an installed adapter.
var errors:=0
func _initialize():run.call_deferred()
func ck(ok:bool,s:String):
	print("PASS " if ok else "FAIL ",s);if not ok:errors+=1
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene;g.trial_auto_enabled=false;g.progression.crisis_cleared=10;g.equip_main_variant("starburst");g._start_trial_battle()
	var pose:={"position":Vector3(500,400,400),"direction":Vector3.FORWARD};var pool=g.get_node("TrialProjectiles")
	var old_friendly:=Node3D.new();var old_hostile:=Node3D.new();g.add_child(old_friendly);g.add_child(old_hostile)
	preload("res://scripts/combat/round_readout.gd").outgoing(old_friendly,Vector3.FORWARD)
	preload("res://scripts/combat/round_readout.gd").incoming(old_hostile)
	ck(old_friendly.has_node("OutgoingTracer") and old_hostile.has_node("IncomingDiamond"),"legacy call arities still usable")
	var bodies:Array=[]
	for pair in [["point_defense","flak"],["rapid","gatling"],["heavy","heavy"],["spread","spread"],["area","area"],["lance","interference"],["anti_air","anti_air"]]:
		pose.model_id=pair[0];var cfg:Dictionary=g.loadout_bridge.variants[pair[1]];var n:int=pool.get_child_count()
		var shot=g._spawn_variant_shots(pose,cfg,"port_0")
		ck(pool.get_child_count()-n==int(cfg.get("pellet_count",1)),str(pair[0])+" real count")
		var tracer=shot.get_node_or_null("OutgoingTracer");var mesh:Mesh=tracer.mesh if tracer is MeshInstance3D else null
		ck(mesh!=null and mesh not in bodies,str(pair[0])+" has distinct physical silhouette");bodies.append(mesh)
		if pair[0]=="anti_air" and tracer!=null:
			ck(tracer.get_child_count()==0,"no fictitious exhaust before travel")
			var positions:Array[Vector3]=[shot.global_position]
			for i in 4:
				shot._physics_process(1./60.);positions.append(shot.global_position)
			for i in tracer.get_child_count():
				var seg:MeshInstance3D=tracer.get_child(i)
				ck(Geometry3D.get_closest_point_to_segment(seg.global_position,positions[-1-i],positions[-2-i]).distance_to(seg.global_position)<.001,"wake centered on real segment")
				if i+1<tracer.get_child_count() and seg.visible:
					var next:MeshInstance3D=tracer.get_child(i+1)
					var end_radius:float=seg.mesh.bottom_radius*seg.global_basis.x.length()
					var next_radius:float=next.mesh.top_radius*next.global_basis.x.length()
					ck(absf(end_radius-next_radius)<.012,"unbroken taper across missile wake joints")
	for jam in [false,true]:
		var incoming=preload("res://features/enemies/projectile.gd").new();incoming.is_jammer=jam;g.add_child(incoming)
		ck(incoming.has_node("IncomingDiamond") and incoming.has_node("IncomingBody"),"enemy warning separated from body, jam="+str(jam))
	var star=g._fire_main_gun();ck(star!=null and star.has_node("OutgoingTracer") and star.get_node("OutgoingTracer").mesh not in bodies,"alternate shell distinct from area round")
	print("FAMILIES errors=",errors);quit(errors)
