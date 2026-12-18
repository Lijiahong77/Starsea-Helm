extends SceneTree
## Reproducible side-seat view; factory encounters are real, wave selection and jam event controlled.
var failed:=0
func ck(ok:bool,label_:String):
	print("PASS " if ok else "FAIL ",label_); if not ok:failed+=1
func _initialize():run.call_deferred()
func tap(k:Key):
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;root.push_input(e,true);e.pressed=false;root.push_input(e,true)
func capture(label_:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg("res://evidence/sector-"+label_+".jpg",0.94)==OK,"player screenshot "+label_)
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene;g.set_tactical_trial_override("support_screen");g.trial_auto_enabled=false;tap(KEY_SPACE)
	for i in 95:await physics_frame
	tap(KEY_3);g.enemy_factory.jammer_hit.emit("port_0");g._process(.41)
	if "--baseline" in OS.get_cmdline_user_args():await capture("before");quit();return
	var panel=g.get_node("Overlay/SectorReadout")
	ck(panel.visible and not g._battle_status.visible,"summary replaces full roster in the side seat")
	ck(panel.contacts.text.contains("干扰机") and not panel.contacts.text.contains("母机"),"starboard contacts exclude distant port carrier")
	ck(panel.condition.text.contains("左舷 1 号") and panel.stats.text.contains("右舷 1 号"),"jammed socket differs from observed seat")
	await capture("after")
	tap(KEY_2);ck(panel.contacts.text.contains("母机") and panel.stats.text.contains("左舷 1 号"),"changing view immediately selects port report")
	var enemy=g.get_node("Interceptors").get_child(1);enemy.global_position=g.get_node("Ship").to_global(Vector3(0,83,7));g._process(.45)
	tap(KEY_3);ck(panel.contacts.text.contains("未见接触"),"moved contact is no longer reported to starboard")
	g._process(6.0);ck(not panel.condition.text.contains("受干扰"),"no stale persistent jam")
	tap(KEY_5);ck(panel.visible and panel.stats.text.contains("仅观察") and not panel.stats.text.contains("耐久"),"stern has no invented weapon")
	tap(KEY_1);ck(not panel.visible and g._battle_status.visible and g._battle_status.text.contains("上方　干扰机"),"bridge retains all live bearings")
	tap(KEY_3)
	for actor in g.get_node("Interceptors").get_children():actor.take_trial_damage(99999)
	ck(not panel.visible and not g._battle_status.visible,"transit clears side presentation")
	print("SECTOR_READOUT failures=",failed);quit(failed)
