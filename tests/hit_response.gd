extends SceneTree
## Same frozen target pose, ordinary production main gun and normal bridge camera.
## Repeat actual shots at controlled intervals to isolate the frame of each contact.
var game
var target
var fails:=0
func _initialize():run.call_deferred()
func ck(ok:bool,label_:String):
	print("PASS " if ok else "FAIL ",label_);if not ok:fails+=1
func capture(label_:String,delay:int):
	for i in delay:await process_frame
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png("res://evidence/response-"+label_+".png")==OK,"captured "+label_)
func fire():
	if not game.get_node("TrialAutoTurrets")._fire_at("main",target):return null
	var shot=game.get_node("TrialProjectiles").get_children().back();shot.set_physics_process(false)
	for i in 160:
		if shot.is_queued_for_deletion():break
		shot._physics_process(1.0/60.0)
	return shot
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;game=current_scene
	game._start_trial_battle();game._remove_enemies();game.get_node("TrialAutoTurrets").set_physics_process(false)
	var pos:Vector3=game.camera.global_position+Vector3(12,11,-71)
	if not game._spawn_wave_member("armored",pos,1.0,"","auto"):quit(1);return
	target=game.get_node("Interceptors").get_children().back();target.set_physics_process(false);target.visual.rotation=Vector3(.12,.72,.05)
	for i in 100:await process_frame
	var hp:float=target.hp;var initial:float=target.shield_hp;var shell:MeshInstance3D=target.shield_visual
	var chip=fire();if chip==null:quit(1);return
	var damage:float=chip.damage
	ck(target.shield_hp==initial-damage and target.hp==hp and not game.has_node("RoundContact"),"absorbed shot has no hull spark or hull damage")
	var actual:Vector3=target.shield_material.get_shader_parameter("source_dir")
	ck(actual.is_equal_approx(shell.to_local(chip.global_position).normalized()),"wave begins at swept contact in shield coordinates")
	await capture("shield",6)
	var last:float=target.shield_hp
	for i in 80:
		if target.shield_hp<=0:break
		last=target.shield_hp;fire();if target.shield_hp>0:await process_frame
	ck(target.shield_hp==0 and target.shield_material.get_shader_parameter("broken") and is_equal_approx(target.hp,hp-maxf(0,damage-last)*target.trial_armor_multiplier),"break only on exhaustion; original overflow preserved")
	await capture("break",6)
	for i in 30:await process_frame
	ck(not is_instance_valid(shell),"broken layer removed")
	var body_hp:float=target.hp
	var hull=fire();if hull==null:quit(1);return
	var spark=game.get_node_or_null("RoundContact")
	ck(spark!=null and spark.global_position.is_equal_approx(hull.global_position) and is_equal_approx(target.hp,body_hp-damage*target.trial_armor_multiplier),"next shot produces only hull response and armored hull damage")
	await capture("hull",2)
	print("CONTACT_SCREEN ",game.camera.unproject_position(target.global_position)/root.get_visible_rect().size," shield ",initial," -> 0; hull ",body_hp," -> ",target.hp)
	print("HIT_RESPONSE failures=",fails);quit(fails)
