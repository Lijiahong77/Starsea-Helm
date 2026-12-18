extends SceneTree
## Construct the two reported encounter shapes through the actual bench picker.
var errors := 0
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ", label)
	if not ok: errors += 1
func run():
	change_scene_to_file("res://features/test_bench/test_bench.tscn"); await scene_changed
	var lab = current_scene
	var mode: OptionButton = lab.fields.wave
	for wanted in [-1,-2,-3]:
		var idx := -1
		for i in mode.item_count:
			if mode.get_item_metadata(i) == wanted: idx=i
		if idx < 0: check(false,"missing preset %d" % wanted); continue
		mode.select(idx); mode.item_selected.emit(idx); lab.start_from_form()
		var g = lab.arena
		check(is_instance_valid(g) and g._wave_active() and g._alive.size() == 1,"active one-target encounter")
		if not is_instance_valid(g): break
		var kept := []
		for key in g._turret_health:
			if g._turret_health[key]>0: kept.append(key)
		kept.sort()
		if wanted == -1:
			check(kept == ["port_0","port_1"] and not g._main_control,"two real automated port mounts")
			for i in 240: await physics_frame
			check(g.port_shots[0]>0 and g.port_shots[1]>0, "both port mounts actually launch")
		else:
			check(kept == (["main","starboard_0"] if wanted == -2 else ["main"]), "surviving mounts %s" % str(kept))
			check(g._turret_health.main == 35 and g._main_control and g.sample.shield_hp>0,"damaged main in takeover, live armored target")
			var auto = g.get_node("TrialAutoTurrets")
			check(auto._aim_angles("main",g.sample.global_position-g.main_muzzle.global_position).is_empty(),"begins outside main arc")
		lab.configure()
		await process_frame
	print("BENCH_COUNTERPLAY failures=",errors); quit(errors)
