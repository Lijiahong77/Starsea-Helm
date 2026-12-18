extends SceneTree
## Use real clears and docking, accelerating enemy defeats only. Never open B.
func _initialize():run.call_deferred()
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene
	var before:bool="--before" in OS.get_cmdline_user_args()
	var ok:=true
	for wave in range(1,4):
		g._start_trial_battle()
		if not g._wave_active():quit(1);return
		for enemy in g.get_node("Interceptors").get_children():enemy.take_trial_damage(99999)
		if not await preload("res://tests/voyage_arrival.gd").wait_for_dock(g):quit(1);return
		var dock=g.dock_console
		var helper=preload("res://tests/voyage_arrival.gd")
		var text:String=helper.below(helper.labels(dock.side),"本段所得")
		ok=ok and not text.is_empty() and dock.is_visible_in_tree() and not g._refit.visible and g.progression.main_variant=="standard"
		if not before:
			if wave==1:ok=ok and "已生效" in text and g._standard_auto_interval()<g.trial_auto_interval
			if wave==2:ok=ok and "已入库，未装配" in text and "空槽" in text and g.progression.is_variant_unlocked("gatling") and g.progression.equipped("port")=="flak" and g.progression.equipped("port2")==""
			if wave==3:ok=ok and "已生效" in text and "空槽" in text and g._standard_speed_multiplier()>1
		print("STOP ",wave," ",text)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
			ok=ok and root.get_texture().get_image().save_jpg("res://evidence/reward-read-"+("before" if before else "after")+"-%d.jpg"%wave,0.96)==OK
	print("REWARD_READ ","PASS" if ok else "FAIL");quit(0 if ok else 1)
