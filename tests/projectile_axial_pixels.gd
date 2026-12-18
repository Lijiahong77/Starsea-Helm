extends SceneTree
## Exact axial camera is a diagnostic of projection, not a simulated cockpit.
func _initialize(): run.call_deferred()
func run():
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-output="): out = a.trim_prefix("--shot-output=") + "/"
	var v := SubViewport.new(); v.size=Vector2i(256,256); v.own_world_3d=true; root.add_child(v)
	v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var cam:=Camera3D.new(); v.add_child(cam); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=4.0
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.BLACK;cam.environment=env
	var shot=preload("res://scripts/combat/trial_projectile.gd").new();shot.position=Vector3(0,0,-10); v.add_child(shot);shot.set_physics_process(false)
	var failures:=0
	for label in ["axial","side"]:
		if label=="side":cam.position=Vector3(10,0,-10);cam.look_at(shot.global_position)
		await RenderingServer.frame_post_draw
		var im:=v.get_texture().get_image();im.save_png(out+label+".png")
		var bounds:=Rect2i();var n:=0
		for y in im.get_height():
			for x in im.get_width():
				if im.get_pixel(x,y).v>.20:
					if n==0:bounds=Rect2i(x,y,1,1)
					else:bounds=bounds.merge(Rect2i(x,y,1,1))
					n+=1
		print("PROJECTED ",label," pixel_bounds=",bounds," lit=",n)
		if n<10 or (label=="axial" and bounds.size.y>1.4*bounds.size.x) or (label=="side" and bounds.size.x<1.5*bounds.size.y):failures+=1
	print("AXIAL_PIXELS failures=",failures);quit(failures)
