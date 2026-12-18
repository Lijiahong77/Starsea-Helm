extends SceneTree
## First leg is unforced; second-leg kills fast-forward the encounter only.
## Snapshot orbit, atmosphere and the fixed-field landing from the normal pilot camera.
var game
var errors:=0
const OUT := "res://evidence/atmospheric-entry/"
func _initialize(): run.call_deferred()
func ck(ok:bool,msg:String):
	print("PASS " if ok else "FAIL ",msg)
	if not ok:errors+=1
func tap(k:Key):
	var e:=InputEventKey.new(); e.keycode=k;e.pressed=true;root.push_input(e,true);e.pressed=false;root.push_input(e,true)
func snap(label_:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();img.resize(800,450,Image.INTERPOLATE_LANCZOS)
	if img.save_jpg(OUT+label_+".jpg",.92)!=OK:errors+=1
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;game=current_scene
	var c=game.station_cues
	for leg in [1,2]:
		tap(KEY_SPACE)
		if leg==2:
			for enemy in game.get_node("Interceptors").get_children():enemy.take_trial_damage(99999.0)
		for t in 6000:
			if game.voyage_phase=="cruise" and game.progression.crisis_cleared==leg:break
			await process_frame
		ck(c._planet.is_visible_in_tree() and c.weather.ring.visible==(leg==2),"planet and appropriate ring on actual leg "+str(leg))
		var initial:float=game.camera.global_position.distance_to(c._planet.global_position)
		var last:float=initial;var monotone:=true;var incoming_density:=0.;var first_density:=-1.;var cut_frame:=-1
		for i in 720:
			if game.voyage_phase=="cruise":
				var d:float=game.camera.global_position.distance_to(c._planet.global_position)
				monotone=monotone and d<=last+.01;last=d;incoming_density=c.weather.opacity
			elif game.voyage_phase=="approach" and cut_frame<0:
				cut_frame=i;first_density=c.weather.opacity
			if i%6==0:await snap("L%d-%03d"%[leg,i])
			if game.voyage_phase=="docked":break
			await process_frame
		print("ENTRY leg=",leg," eye_to_center=",initial," -> ",last," cover_before_after=",incoming_density,"/",first_density," cut_frame=",cut_frame)
		ck(monotone and initial-last>400. and last>175.,"camera approaches without entering planet")
		ck(cut_frame>0 and incoming_density>.999 and first_density>.999,"geography switch inside opaque cloud")
		ck(game.voyage_phase=="docked" and not c.weather.mist.visible and not c._planet.visible and c._berth.visible,"stable berth, no residual veil or planet")
		await snap("L%d-landed"%leg)
	print("ATMOSPHERIC_ENTRY errors=",errors);quit(errors)
