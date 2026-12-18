extends SceneTree
## Real factory shots; hold the shooters, not their actual projectiles. No HUD overlays.
var out:String
var shots:Array=[]
func _initialize():run.call_deferred()
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-output="):out=arg.trim_prefix("--shot-output=")+"/"
	if out.is_empty():quit(1);return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene;g._start_trial_battle();g._remove_enemies();g.get_node("TrialAutoTurrets").set_physics_process(false)
	for i in 100:await process_frame
	g.enemy_factory.projectile_spawned.connect(func(s,_enemy):shots.append(s))
	var m:Node3D=g.main_muzzle;var aim:=m.global_basis.y.normalized();var hp:float=g._turret_health.main
	var enemies:Array=[]
	for role in ["bomber","jammer"]:
		var lateral:float=-14. if role=="bomber" else 14.
		var loc:=m.global_position+aim*54.+Vector3(lateral,7,0)
		if not g._spawn_wave_member(role,loc,1.,"","auto"):quit(1);return
		var e=g.get_node("Interceptors").get_child(-1);e.set_physics_process(false);e._target_key="main";enemies.append(e)
		var lip:Node3D=e.find_child("Bomber_Muzzle" if role=="bomber" else "Jammer_Muzzle",true,false)
		var dest:Vector3=g._find_trial_target(loc,"main").position
		for j in 5:e.visual.look_at(e.visual.global_position+(dest-lip.global_position).normalized(),Vector3.UP,true)
		e.attack_requested.emit(e)
		if shots.size()!=enemies.size() or not shots[-1].has_node("IncomingDiamond") or not shots[-1].has_node("IncomingBody"):print("FAIL factory ",role);quit(1);return
		print("INCOMING ",role," origin=",lip.global_position," axis=",shots[-1].direction," damage=",shots[-1].damage)
	if not g.get_node("TrialAutoTurrets")._fire_at("main",enemies[0]):quit(1);return
	for i in 160:
		await RenderingServer.frame_post_draw
		if i in [2,8,18,26]:
			var im:=root.get_texture().get_image();if im.save_png(out+"crossfire-%02d.png"%i)!=OK:quit(1);return
			for s in shots:
				if is_instance_valid(s):print("VISIBLE ",i," jammer=",s.is_jammer," p=",s.global_position," px=",g.camera.unproject_position(s.global_position))
		if g._turret_health.main<hp and g.is_turret_jammed("main"):break
	var ok:bool=g._turret_health.main<hp and g.is_turret_jammed("main")
	print("INCOMING_CONTACT hp_before=",hp," hp_after=",g._turret_health.main," jam=",g.is_turret_jammed("main"));quit(0 if ok else 1)
