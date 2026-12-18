extends SceneTree
## Real HUD, real notice paths. Sizes are set on the window; audio is muted at
## its own mixer so only the visual channel can be judged.
var fails:=0
func ck(ok:bool,msg:String):
	print("PASS " if ok else "FAIL ",msg);if not ok:fails+=1
func key(k:Key):
	for d in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=d;root.push_input(e,true)
func snap(name:String):
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg("res://evidence/comfort-"+name+".jpg",0.96)==OK,"captured "+name)
func overflowing(node:Node,hits:Array):
	for c in node.find_children("*","Label",true,false):
		var l:=c as Label
		if l.is_visible_in_tree() and not l.autowrap_mode and l.size.x>0.0 and l.get_minimum_size().x>l.size.x+1.0:hits.append(l.name+" "+str(l.get_minimum_size().x)+">"+str(l.size.x))
	for c in node.get_children():overflowing(c,hits)
func lose_all(g):
	for k in g._turret_health.keys():g.enemy_factory.turret_hit.emit(k,99999.0)
func _initialize():run.call_deferred()
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene
	key(KEY_SPACE);await process_frame
	ck(g._wave_active(),"voyage started")
	# Muted at the mixer: the sound channel cannot be the only cue.
	g.bridge_audio.muted=true;g.bridge_audio._apply_mix()
	g._apply_jam("port_0");await process_frame
	ck("左舷 1 号" in g._hit_notice.text and "受干扰" in g._hit_notice.text and g._hit_notice.visible,"silent jam names the socket in the notice")
	ck(g._jam_cues.port_0.is_visible_in_tree(),"silent jam keeps its socket ring")
	await snap("silent-jam")
	lose_all(g);await process_frame;await process_frame
	ck(g.voyage_phase=="defeat" and g._battle_result.is_visible_in_tree() and "主炮" in g._battle_result.text,"silent loss still names every mount, including the main gun")
	var hits:Array=[];overflowing(g,hits);print("OVERFLOW ",hits)
	ck(hits.is_empty(),"seven-mount recap fits at the shipped window")
	await snap("silent-seven")
	g.bridge_audio.muted=false;g.bridge_audio._apply_mix()
	for size in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(2560,1080)]:
		DisplayServer.window_set_size(size);await process_frame;await process_frame;await process_frame
		var win:=DisplayServer.window_get_size();var img:=root.get_texture().get_image()
		print("SIZE requested=",size," window=",win," image=",Vector2i(img.get_width(),img.get_height())," logic=",root.get_visible_rect().size)
		ck(win==size and img.get_height()>0,"window and backbuffer follow "+str(size))
		await snap("size-%dx%d"%[size.x,size.y])
	DisplayServer.window_set_size(Vector2i(1920,1080));await process_frame;await process_frame
	hits.clear();overflowing(g,hits)
	print("OVERFLOW ",hits)
	ck(hits.is_empty(),"no visible label is narrower than its own text")
	# Bring a real incoming round into the bridge camera for the grayscale pass.
	key(KEY_R);await process_frame;key(KEY_SPACE);await process_frame
	g.get_node("TrialAutoTurrets").set_physics_process(false)
	for e in g.get_node("Interceptors").get_children():e.set_physics_process(false)
	if not g._spawn_wave_member("bomber",Vector3(-9,13,-56),1.0,"",""):ck(false,"bomber spawned");print("COMFORT failures=",fails);quit(fails);return
	var made:=true
	print("SPAWN made=",made," children=",g.get_node("Interceptors").get_child_count())
	await process_frame
	print("SPAWN next children=",g.get_node("Interceptors").get_child_count())
	if not made:ck(false,"bomber spawned");print("COMFORT failures=",fails);quit(fails);return
	var kids:Array=g.get_node("Interceptors").get_children()
	print("SPAWN kids=",kids.map(func(n):return str(n.name)+":"+str(n.get("hp"))))
	var bomber:Node3D=kids.back();bomber.set_physics_process(false)
	var lip:Node3D=bomber.find_child("Bomber_Muzzle",true,false)
	bomber._target_key="main"
	var aim:Vector3=g._turret_position("main")
	bomber.visual.look_at(bomber.visual.global_position+(aim-lip.global_position).normalized(),Vector3.UP,true)
	var incoming:Array=[]
	g.enemy_factory.projectile_spawned.connect(func(shot,_e):incoming.append(shot))
	for i in 150:
		bomber.attack_requested.emit(bomber)
		await physics_frame
		if not incoming.is_empty():break
	ck(not incoming.is_empty(),"bomber fired through the real factory")
	var round:Node3D=incoming.back()
	round.set_physics_process(false)
	for i in 3:round._physics_process(1.0/60.0)
	await process_frame
	ck(g.camera.is_position_in_frustum(round.global_position),"incoming round inside the bridge frustum")
	print("ROUND_SCREEN ",g.camera.unproject_position(round.global_position)/root.get_visible_rect().size," dist=",g.camera.global_position.distance_to(round.global_position))
	await snap("incoming")
	print("COMFORT failures=",fails);quit(fails)
