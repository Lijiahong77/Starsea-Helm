extends SceneTree
## Controlled review camera on the actual playable factory. No change to shipped camera or lighting.
const OUT := "res://evidence/enemies_v01/"
var failures := 0
func _initialize(): run.call_deferred()
func capture(label: String):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUT+label+".png") != OK: failures += 1
	else: print("CAPTURE ",label)
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();root.add_child(game)
	game.trial_auto_enabled=false;game.progression.wave_index=6;game._start_trial_battle()
	for i in 185: await physics_frame
	await capture("wave7_bridge") # Real HUD, player eye and normal wave flight; controlled wave index.
	var key:=InputEventKey.new();key.keycode=KEY_3;key.pressed=true;root.push_input(key,true)
	key.pressed=false;root.push_input(key,true)
	for i in 12:await physics_frame
	await capture("wave7_starboard")
	game._remove_enemies()
	game.set_process(false);game.set_physics_process(false)
	game.get_node("Overlay").hide()
	var cam:=Camera3D.new();root.add_child(cam);cam.make_current();cam.fov=43
	var location:=Vector3(0,95,-60)
	for kind in ["interceptor","bomber","armored","jammer","drone_carrier","drone"]:
		var enemy=game.enemy_factory.spawn_enemy(kind,location,game.get_node("Interceptors"));enemy.set_physics_process(false)
		var size:float={"interceptor":6,"bomber":13.1,"armored":19.3,"jammer":13.5,"drone_carrier":14.2,"drone":2.9}[kind]
		cam.global_position=location+Vector3(0.69,0.66,1.02)*size;cam.look_at(location)
		await capture(kind)
		if kind=="jammer":
			enemy.apply_interference(2.0,0.8,0.7);await capture("jammer_interfered")
		if kind=="armored":
			enemy.take_trial_damage(enemy.shield_hp);await create_timer(0.5).timeout;await capture("armored_broken")
		enemy.free()
	game.free();cam.free();await process_frame
	print("V01_PORTRAITS failures=",failures);quit(failures)
