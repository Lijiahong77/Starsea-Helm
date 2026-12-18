extends SceneTree
## Read-only observation of the default first stop. Optional second run adds two
## damage events through the normal handler to see what the same panel says.
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene
	var multi:bool="--multi" in OS.get_cmdline_user_args()
	var intact:bool="--intact" in OS.get_cmdline_user_args()
	var k:=InputEventKey.new();k.keycode=KEY_SPACE;k.pressed=true;root.push_input(k,true);k.pressed=false;root.push_input(k,true)
	if not g._wave_active():quit(1);return
	if intact:
		# Finish before incoming damage, through the regular enemy/clear handlers.
		for enemy in g.get_node("Interceptors").get_children():enemy.take_trial_damage(99999)
	if multi:
		g._apply_enemy_damage("port_0",g._turret_health.port_0)
		g._apply_enemy_damage("starboard_0",12.0)
	for i in 8000:
		await physics_frame
		if g.voyage_phase in ["docked","defeat"]:break
	if g.voyage_phase!="docked":print("NO_BERTH ",g.voyage_phase);quit(1);return
	for i in 72:await process_frame
	var panel=g.voyage_panel
	var ok:bool=panel.visible and not g._refit.visible and g.progression.crisis_cleared==1
	print("TITLE ",panel.title.text,"\nTECH ",panel.technician.text,"\nREPORT\n",panel.damage.text,"\nSAVE ",panel.checkpoint_status.text)
	var count:=0
	for key in g.last_damage_report:
		var row:Dictionary=g.last_damage_report[key]
		if row.status not in ["damaged","lost"]:continue
		count+=1
		print("SERVICE ",key," ",row.name," arrival=",row.end_hp," live=",g._turret_health[key]," max=",row.start_hp," name_in_tech=",row.name in panel.technician.text)
		ok=ok and g._turret_health[key]==row.start_hp and row.end_hp<row.start_hp and row.name in panel.damage.text
	var header_ok:=false
	for label in panel.find_children("*","Label",true,false):
		if "到站时的炮况" in label.text and label.is_visible_in_tree():header_ok=true
	ok=ok and header_ok
	if intact:ok=ok and count==0 and "无需维修" in panel.technician.text and not "修好了" in panel.technician.text
	elif multi:ok=ok and count==3 and "左舷 1 号送来时已经停摆" in panel.technician.text and "三门炮，都修好了" in panel.technician.text
	else:ok=ok and count==1 and "顶部 1 号" in panel.technician.text and "已经修好了" in panel.technician.text
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		ok=ok and root.get_texture().get_image().save_jpg("res://evidence/docked-receipt-"+("intact" if intact else ("multi" if multi else "natural"))+".jpg",0.97)==OK
	print("DOCKED_DAMAGE_REVIEW ","PASS" if ok else "FAIL");quit(0 if ok else 1)
