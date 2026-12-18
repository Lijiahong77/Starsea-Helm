extends SceneTree
const Dock := preload("res://tests/voyage_arrival.gd")
## Normal entry, unmodified enemies and auto fire. Drive only actual UI events.
var g
var observed := 0
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, text: String):
	print(("PASS " if ok else "FAIL ")+text)
	if not ok: failures += 1
func tap(code: Key):
	for down in [true, false]:
		var e := InputEventKey.new(); e.keycode=code; e.pressed=down; root.push_input(e,true)
func point(control: Control, click := false):
	var p := control.get_global_rect().get_center()
	var e := InputEventMouseMotion.new(); e.position=p; e.global_position=p; root.push_input(e,true)
	if click:
		for down in [true,false]:
			var b := InputEventMouseButton.new(); b.button_index=MOUSE_BUTTON_LEFT; b.position=p; b.global_position=p; b.pressed=down; root.push_input(b,true)
func dock(wave: int) -> bool:
	tap(KEY_SPACE)
	for i in 7000:
		await physics_frame
		if g.voyage_phase == "docked" or g.voyage_phase == "defeat": break
	return g.voyage_phase == "docked" and g.dock_console.is_visible_in_tree() and g.progression.crisis_cleared == wave
func work_receipt() -> String:
	if not Dock.press(g.dock_console, "WorkLog"): check(false, "work log unavailable"); return ""
	var words := Dock.labels(g.dock_console.side)
	tap(KEY_ESCAPE)
	for line in words:
		if line.begins_with("上站改装回执"): return line
	return ""
func frame_image(label: String):
	var dir := OS.get_environment("REFIT_TRACE_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join(label+".png")) == OK,"captured " + label)
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")); await scene_changed
	g=current_scene
	if not is_instance_valid(g.get_node_or_null("Overlay/DockConsole")): print("FAIL dock console absent"); quit(1); return
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(shot):
		if "auto_source" in shot and shot.auto_source == "port_1": observed += 1)
	for wave in [1,2]:
		if not await dock(wave): print("FAIL early docking ",wave); quit(1); return
	check(work_receipt().is_empty(),"no change has no receipt")
	var refit=g.dock_console
	var warning := Dock.below(Dock.labels(refit.side), "下段预警")
	var depart := refit.find_child("Depart",true,false) as Button
	check(depart and depart.is_visible_in_tree() and not depart.disabled and depart.text.contains("保持装配并出发"),"saving does not hide the option to depart unchanged")
	if "--keep" in OS.get_cmdline_user_args():
		var original:Dictionary=g.loadout.duplicate(true)
		print("KEEP forecast=",warning)
		if not await dock(3):print("FAIL unchanged third dock");quit(1);return
		check(g.loadout==original and observed==0 and work_receipt().is_empty(),"same voyage without B, no shots from empty port 2 or false refit receipt")
		print("REFIT_KEEP failures=",failures);quit(failures);return
	tap(KEY_B); await process_frame
	if not Dock.press(refit,"Slot_port_0") or not Dock.press(refit,"Option_rapid"): check(false,"select current port 1 and rapid candidate");quit(1);return
	var words: String=refit.status.text.replace(".0", "").replace(" ", "")
	print("COMPARE ",words)
	check(refit.status.is_visible_in_tree() and words.contains("自动间隔3→1.5秒") and words.contains("射程120→100米") and words.contains("耐久80→60") and not warning.is_empty() and Dock.below(Dock.labels(refit.side),"下段预警")==warning,"selected candidate compares all three stats next to the same forecast")
	check(g.loadout.port == ["point_defense", ""],"selecting a replacement does not equip it")
	tap(KEY_B)
	if not Dock.press(refit,"Slot_port_1"): check(false,"select empty port 2");quit(1);return
	await process_frame; await process_frame
	var rapid := refit.find_child("Option_rapid",true,false) as Button
	if not rapid or not rapid.is_visible_in_tree(): check(false,"rapid option absent");quit(1);return
	point(rapid,true); await process_frame
	var added: String=refit.status.text.replace(".0", "").replace(" ", "")
	print("ADD ",added)
	var details := "\n".join(Dock.labels(refit.side)).replace(" ", "")
	check(details.contains("现装空槽") and added.contains("候选速射炮") and added.contains("自动间隔1.5秒") and added.contains("射程100米") and added.contains("耐久60") and not added.contains("→") and g.loadout.port[1]=="","mouse selection shows empty socket candidate stats without equipping")
	await frame_image("refit-second-stop")
	check(await Dock.install(refit),"confirmation runs the installation to completion"); tap(KEY_ESCAPE)
	check(g.loadout.port == ["point_defense","rapid"] and Dock.below(Dock.labels(refit.side),"下段预警") == warning,"only selected empty mount changed")
	if not await dock(3): print("FAIL third dock"); quit(1); return
	var receipt := work_receipt()
	print("PORT2_REAL_ROUNDS=",observed," RECEIPT ",receipt)
	check(observed>0 and receipt.contains("左舷 2 号：新增速射近防炮，本段有开火") and not receipt.contains("左舷 1 号"),"third station receipt matches independently observed physical shots")
	check(Dock.press(refit,"WorkLog"),"show receipt for capture")
	await frame_image("third-stop-receipt")
	print("REFIT_DECISION failures=",failures); quit(failures)
