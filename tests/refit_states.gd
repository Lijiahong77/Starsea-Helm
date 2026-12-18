extends SceneTree
var g
var fails:=0
func _initialize():run.call_deferred()
func ck(ok:bool,n:String):
	print("PASS " if ok else "FAIL ",n);if not ok:fails+=1
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
func shot(label_:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg("res://evidence/refit-state-"+label_+".jpg",.93)==OK,"image "+label_)
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
	# Controlled clears unlock just the first replacement; normal dock and UI inputs.
	for i in 2:
		tap(KEY_SPACE)
		for enemy in g.get_node("Interceptors").get_children():enemy.take_trial_damage(99999)
		tap(KEY_SPACE);tap(KEY_SPACE)
	tap(KEY_B);await process_frame
	var ui=g.dock_console;var helper=preload("res://tests/voyage_arrival.gd")
	if not helper.press(ui,"Slot_port_0"):ck(false,"slot reachable");quit(1);return
	var old:Button=ui.find_child("Option_point_defense",true,false);var next:Button=ui.find_child("Option_rapid",true,false);var lock:Button=ui.find_child("Option_heavy",true,false)
	ck(old.text.begins_with("✓") and not next.text.contains("未解锁") and lock.text.contains("未解锁"),"non-color cues distinguish fitted, available and locked")
	helper.press(ui,"Option_heavy");ck(ui.main_action.disabled and ui.status.text.contains("第 4 波"),"locked preview explains gate")
	next.grab_focus();await process_frame;ck(ui.candidate=="heavy" and g.loadout.port[0]=="point_defense","focus changes no candidate or loadout")
	helper.press(ui,"Option_rapid");ck(not ui.main_action.disabled and g.loadout.port[0]=="point_defense","eligible preview awaits separate confirmation")
	await shot("compare");ck(await helper.install(ui),"installation finishes")
	ck(g.progression.equipped("port")=="gatling" and ui.find_child("Option_rapid",true,false).text.begins_with("✓") and ui.main_action.disabled,"commit moves installed badge")
	helper.press(ui,"NextSlot");ck(ui.selected=="port_1" and ui.main_action.disabled and ui.candidate=="","empty socket cannot be removed");helper.press(ui,"Option_rapid");ck(not ui.main_action.disabled,"empty socket accepts eligible fit")
	var back:Button=ui.find_child("Back",true,false)
	await process_frame;ck(root.get_visible_rect().encloses(back.get_global_rect()) and root.get_visible_rect().encloses(ui.main_action.get_global_rect()),"actions inside viewport")
	tap(KEY_ESCAPE);ck(g.voyage_phase=="docked" and not g._wave_active(),"exit without departing")
	print("REFIT_STATES failures=",fails);quit(fails)
