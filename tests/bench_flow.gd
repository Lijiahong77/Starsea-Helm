extends SceneTree
var fails := 0
var lab
func _initialize(): run.call_deferred()
func check(ok: bool, title: String):
	print("PASS " if ok else "FAIL ", title)
	if not ok: fails += 1
func press(code: Key):
	var e := InputEventKey.new()
	e.keycode = code
	for down in [true,false]:
		e.pressed = down
		root.push_input(e,true)
func ticks(n):
	for i in n: await physics_frame
func select(id: String, val: Variant):
	var list: OptionButton = lab.fields[id]
	for i in list.item_count:
		if list.get_item_metadata(i) == val:
			list.select(i)
			list.item_selected.emit(i)
			return
	check(false,"missing " + id)
func click(control: Control):
	var e := InputEventMouseButton.new()
	e.position = control.get_global_rect().get_center()
	e.button_index = MOUSE_BUTTON_LEFT
	for down in [true,false]:
		e.pressed = down
		root.push_input(e,true)
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	check(not current_scene.equip_main_variant("beam"),"normal run rejects beam")
	press(KEY_F2)
	await scene_changed
	lab = current_scene
	check(lab.menu.visible, "F2 opens bench")
	select("weapon","beam")
	await process_frame
	if OS.has_environment("BENCH_CAPTURE") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_environment("BENCH_CAPTURE")) == OK,"saved actual menu")
	click(lab.find_child("StartTrial",true,false))
	await ticks(3)
	if not is_instance_valid(lab.arena): check(false,"GUI starts"); quit(1); return
	var a = lab.arena
	check(a._main_control and a.progression.main_variant == "beam" and a._alive.size()==1,"direct beam vs single armored")
	var start: float = a.sample.shield_hp
	var down := InputEventMouseButton.new(); down.button_index = MOUSE_BUTTON_LEFT; down.pressed = true
	if DisplayServer.get_name() == "headless": a._fire_main_gun()
	else: root.push_input(down,true)
	await ticks(24)
	print("actual shield before/after ",start,"/",a.sample.shield_hp)
	check(a.sample.shield_hp < start and a.sample.hp == a.sample.max_hp, "shield damage, hull intact")
	press(KEY_F3); await ticks(4)
	check(a != lab.arena and lab.arena.sample.shield_hp == start and not lab.arena._alternate_main.has_beam(),"F3 restores fresh target and gun")
	press(KEY_F2); await ticks(4)
	check(lab.menu.visible and lab.value("weapon") == "beam" and root.get_tree().get_nodes_in_group("trial_enemies").is_empty(),"no ghost targets; selection retained")
	select("weapon","area"); select("count",3); select("enemy","interceptor"); select("auto_fire",true)
	click(lab.find_child("StartTrial",true,false)); await ticks(180)
	a = lab.arena
	print("area kills ",a._destroyed_count," alive ",a._alive.size())
	check(a.loadout.port[0]=="area" and (a._destroyed_count > 0 or a.sample.hp < a.sample.max_hp),"real auto port area damage")
	press(KEY_F2); await ticks(4)
	select("wave",9); select("weapon","standard"); select("growth",8)
	click(lab.find_child("StartTrial",true,false)); await ticks(4)
	a = lab.arena
	check(a._wave_active() and a._wave_index == 9 and a._alive.size()>3 and is_equal_approx(a._standard_gun_interval(true),1.0/6.0),"direct wave 9, upgraded gun")
	press(KEY_F2); await ticks(4)
	select("wave",0); select("auto_fire",false); select("count",1)
	var weapons: OptionButton = lab.fields.weapon
	var kinds: OptionButton = lab.fields.enemy
	for i in weapons.item_count:
		var id: String = weapons.get_item_metadata(i)
		select("weapon",id); select("enemy",kinds.get_item_metadata(i % kinds.item_count))
		click(lab.find_child("StartTrial",true,false)); await ticks(2)
		a = lab.arena
		var hp: float = a.sample.hp
		var shield: float = a.sample.shield_hp if "shield_hp" in a.sample else 0.0
		if a._view_index == 0: a._fire_main_gun()
		else: a._fire_sub_gun()
		await ticks(80)
		check(not is_instance_valid(a.sample) or a.sample.hp < hp or ("shield_hp" in a.sample and a.sample.shield_hp < shield),"direct load and live hit: " + id)
		press(KEY_F2); await ticks(3)
	var back: Button
	for b in lab.menu.find_children("*","Button",true,false):
		if b.text.begins_with("离开测试台"): back=b
	click(back); await scene_changed
	check(current_scene.progression.wave_index == 0 and not current_scene.equip_main_variant("beam"),"exit clean, no unlock leak")
	print("BENCH failures=",fails); quit(fails)
