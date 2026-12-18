extends SceneTree
## Production wave and observation seat; fix carrier position only for matched images.
const DT := 1.0 / 60.0
var game
var carrier
var failed := 0
var releases := 0
var baseline := false
var filming := false
func _initialize(): run.call_deferred()
func ck(ok:bool, what:String):
	print("PASS " if ok else "FAIL ",what); if not ok: failed+=1
func snap(label_:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var at:Vector2=game.camera.unproject_position(carrier.visual.global_position)/root.get_visible_rect().size
	print("FRAME ",label_," center=",at," range=",game.camera.global_position.distance_to(carrier.global_position)," ticks=",carrier._bay_elapsed)
	ck(im.save_png("res://evidence/carrier-"+("before-" if baseline else "after-")+label_+".png")==OK,"save "+label_)
func run():
	baseline="--baseline" in OS.get_cmdline_user_args()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")); await scene_changed
	game=current_scene;game.trial_auto_enabled=false;game.progression.wave_index=6;game._start_trial_battle()
	for enemy in game.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		if enemy.get_meta("enemy_kind","")=="drone_carrier":carrier=enemy
	if carrier==null: quit(1);return
	filming="--film" in OS.get_cmdline_user_args()
	game.enemy_factory.drone_spawned.connect(func(drone):releases+=1;drone.set_physics_process(filming))
	var cruise_speed:float=carrier.speed
	carrier.global_position=Vector3(80,9,7);carrier.speed=0.0
	var key:=InputEventKey.new();key.keycode=KEY_3;key.pressed=true;root.push_input(key,true);key.pressed=false;root.push_input(key,true)
	for i in 30:await process_frame
	if filming:
		carrier.speed=cruise_speed
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/carrier-motion"))
		for i in 150:
			carrier._physics_process(DT)
			await process_frame
			if i%3==0:
				await RenderingServer.frame_post_draw
				if root.get_texture().get_image().save_jpg("res://evidence/carrier-motion/%03d.jpg"%int(i/3),0.95)!=OK:failed+=1
		ck(releases==1,"moving release with live child in shot")
		print("BAY_FILM failures=",failed);quit(failed);return
	for i in 160:
		carrier._physics_process(DT)
		if carrier.bay_is_opening():break
	ck(carrier.bay_is_opening(),"actual opening at controlled distance")
	for side in 2:
		for i in 600:
			if carrier.bay_is_opening():break
			carrier._physics_process(DT)
		if not carrier.bay_is_opening():ck(false,"window absent");break
		await snap("LR".substr(side,1)+"-early")
		for i in 53:carrier._physics_process(DT)
		ck(carrier._bay_lamps[2*side].is_visible_in_tree() and not carrier._bay_lamps[2*(1-side)].is_visible_in_tree() and releases==side,"only next physical bay marked before child "+str(side))
		await snap("LR".substr(side,1)+"-open")
		for i in 40:
			carrier._physics_process(DT)
			if releases>side:break
		ck(releases==side+1 and not carrier._bay_lamps[2*side].is_visible_in_tree(),"release extinguishes active marker "+str(side))
	print("BAY_SIGHTLINE failures=",failed);quit(failed)
