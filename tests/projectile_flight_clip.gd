extends SceneTree
## Fixed 60 sim/render ticks per second; encode every other native frame at 30 fps.
## No time scaling or single-stepping. Two normal-speed takes: captain's view and port gun.
func _initialize():run.call_deferred()
func key(k:Key):
	for d in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=d;root.push_input(e,true)
func click(b:MouseButton):
	for d in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=b;e.pressed=d;root.push_input(e,true)
func run():
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-output="):out=arg.trim_prefix("--shot-output=")+"/clip/"
	if out.is_empty():quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene;key(KEY_SPACE);var pool=g.get_node("TrialProjectiles");var counts:={"manual":0,"auto":0}
	pool.child_entered_tree.connect(func(n):
		if n.get("auto_source")!=null:counts["manual" if n.auto_source=="" else "auto"]+=1)
	for tick in 420:
		if tick==12 or tick==195 or tick==217:click(MOUSE_BUTTON_RIGHT)
		if tick==208:key(KEY_2)
		if tick in [35,95,155,245,350]:click(MOUSE_BUTTON_LEFT)
		await RenderingServer.frame_post_draw
		if tick%2==0 and root.get_texture().get_image().save_jpg(out+"%04d.jpg"%int(tick/2),.94)!=OK:quit(1);return
	print("CLIP frames=210 sim_hz=60 playback_hz=30 counts=",counts," phase=",g._battle_state)
	quit(0 if counts.manual>0 else 1)
