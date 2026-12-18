extends SceneTree
## Use native captured mouse on a private graphical desktop; never send OS input.
var fails:=0
var g
var rounds:=0
func ck(ok:bool, label:String):
	print("PASS " if ok else "FAIL ",label);if not ok:fails+=1
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
func btn(k:MouseButton,down:bool):
	var e:=InputEventMouseButton.new();e.button_index=k;e.pressed=down;root.push_input(e,true)
func take():btn(MOUSE_BUTTON_RIGHT,true);btn(MOUSE_BUTTON_RIGHT,false)
func image(tag:String):
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_jpg("res://evidence/command-handoff-"+tag+".jpg",0.96)==OK,"capture "+tag)
func _initialize():run.call_deferred()
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;g=current_scene
	ck("空格出发" in g.instructions.text and "独立试验" in g.instructions.text,"departure separates voyage from F2")
	g.trial_auto_enabled=false;key(KEY_SPACE)
	ck(not g._main_control and "右键接管主炮" in g.instructions.text and not "F2" in g.instructions.text,"observation before takeover")
	key(KEY_F2);await process_frame;ck(current_scene==g and g._wave_active(),"F2 does not interrupt voyage")
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(_s): rounds+=1)
	take();ck(g._main_control and "左键单击" in g.instructions.text,"standard describes click")
	btn(MOUSE_BUTTON_LEFT,true)
	for i in 90:await physics_frame
	btn(MOUSE_BUTTON_LEFT,false);ck(rounds==1,"holding standard after a click does not repeat")
	btn(MOUSE_BUTTON_LEFT,true);btn(MOUSE_BUTTON_LEFT,false);ck(rounds==2,"second click fires after reload")
	take();key(KEY_2);take();ck(g._main_control and "左键单击" in g.instructions.text and "左舷" in g.instructions.text,"side gun is click, not beam")
	key(KEY_5);take();ck(not g._main_control and "只能观察" in g.instructions.text,"stern never promises fire")
	for mount in ["main","port_0","starboard_0","dorsal_0"]:g.enemy_factory.turret_hit.emit(mount,99999)
	ck(g.voyage_phase=="defeat" and "R" in g._battle_result.text and "出发单" in g._battle_result.text,"restart destination explicit")
	await image("loss");key(KEY_R);await process_frame
	ck(not g._wave_active() and "舰长出发单" in g.instructions.text,"restart waits at departure")
	g.progression.crisis_cleared=10;ck(g.equip_main_variant("beam"),"controlled fit of unlocked beam")
	key(KEY_SPACE);take();ck(g._main_control and "按住左键" in g.instructions.text and "松开即停" in g.instructions.text and "聚束" in g.instructions.text,"beam names weapon and held trigger")
	await image("beam");key(KEY_P);await process_frame;ck(paused,"help pauses");key(KEY_P);await process_frame;ck(not paused,"help resumes")
	print("COMMAND_HANDOFF failures=",fails);quit(fails)
