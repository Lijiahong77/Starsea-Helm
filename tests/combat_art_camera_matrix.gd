extends SceneTree
## Render 7 battle skins on all 6 real sockets in the playable scene. Each row is
## one weapon. Columns: neutral, elevated, left/down, right/down (dorsal: also
## both quarter turns). Force only the loadout/pose, never change the camera rig.
const OUTPUT := "res://evidence/camera_matrix/"
func _initialize(): review.call_deferred()
func review():
	if DisplayServer.get_name()=="headless": quit(2);return
	var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();root.add_child(g)
	g.trial_auto_enabled=false
	g._start_trial_battle();g._remove_enemies()
	g.set_process(false);g.set_physics_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var total:=0
	for sector in ["port","starboard","dorsal"]:
		for slot in 2:
			var sheet:=Image.create_empty((6 if sector=="dorsal" else 4)*240,7*135,false,Image.FORMAT_RGB8)
			var row:=0
			for id in ["point_defense","rapid","heavy","spread","anti_air","area","interference"]:
				var key:="%s_%s"%[sector,slot];g._turret_health[key]=80
				var model:String="lance" if id=="interference" else id
				if not g.loadout_bridge.install(sector,slot,model,g.REFIT_VARIANTS[id]):quit(3);return
				g.loadout[sector][slot]=id;g._select_sector(sector,slot);g._main_control=true;g._sub_follow_active=true;g.get_node("Overlay/Crosshair").show()
				var ref:Vector3=g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2];var center:=atan2(-ref.x,-ref.z)
				var limit:float=g.dorsal_yaw_limit_degrees if sector=="dorsal" else g.sub_yaw_limit_degrees
				var poses:Array=[[0,0],[0,g.sub_elevation_limit_degrees],[-limit,-g.sub_depression_limit_degrees],[limit,-g.sub_depression_limit_degrees]]
				if sector=="dorsal":poses.append_array([[-90,-g.sub_depression_limit_degrees],[90,-g.sub_depression_limit_degrees]])
				for col in poses.size():
					g._yaw=center+deg_to_rad(poses[col][0]);g._pitch=deg_to_rad(poses[col][1]);g._aim_sub_gun();g._apply_rotation();g.loadout_bridge.sync_visuals();g._update_takeover_reticle()
					await RenderingServer.frame_post_draw
					var im:=root.get_texture().get_image();im.resize(240,135,Image.INTERPOLATE_BILINEAR);im.convert(Image.FORMAT_RGB8);sheet.blit_rect(im,Rect2i(0,0,240,135),Vector2i(col*240,row*135));total+=1
				row+=1
			if sheet.save_jpg(OUTPUT+"%s_%s.jpg"%[sector,slot],0.92)!=OK:quit(4);return
	print("CAMERA_MATRIX images=",total);quit(0 if total==196 else 1)
