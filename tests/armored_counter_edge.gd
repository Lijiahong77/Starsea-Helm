extends SceneTree
## Check real opposing and friendly rounds, not coverage against its own angle test.
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, label_: String):
	print("PASS " if ok else "FAIL ", label_)
	if not ok: failures += 1
func run():
	var g = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(g); g._start_trial_battle(); g._remove_enemies()
	var guns = g.get_node("TrialAutoTurrets")
	var pool = g.get_node("TrialProjectiles")
	for spec in [["main", -49.5, 50.0], ["main", 49.5, -50.0], ["starboard_0", -137.5, -18.0], ["port_0", 18.5, 138.0]]:
		var key: String = spec[0]
		for k in g._turret_health: g._turret_health[k] = 80.0 if k == key else 0.0
		var joints: Array = guns._joints(key)
		var point: Vector3 = joints[0].global_position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(spec[1])) * 85.0 + Vector3.UP * 8.0
		var e = g.enemy_factory.spawn_enemy("armored",point,g.get_node("Interceptors")); e.set_physics_process(false)
		joints[0].rotation.y = deg_to_rad(spec[2]); joints[1].rotation.x = 0
		g.loadout_bridge.sync_visuals()
		var before: Transform3D = joints[0].transform
		var covered: bool = guns.can_counter_from(e, point)
		check(before.is_equal_approx(joints[0].transform), "coverage does not move " + key)
		guns.cooldowns[key] = 0.0; guns._physics_process(1.0/60)
		for shot in pool.get_children():
			for i in 180:
				if shot.is_queued_for_deletion(): break
				shot._physics_process(1.0/60)
			shot.free()
		check(covered and e.shield_hp < e.shield_max, "%s at %s from opposite stop: auto acquires and strips shield" % [key,spec[1]])
		e.free()
	# Real heavy emitter: first-pass parallax used to permit this elevated point
	# despite the main mount failing its second aiming pass. Only main is alive.
	for k in g._turret_health: g._turret_health[k] = 80.0 if k == "main" else 0.0
	g._aim_main_gun(deg_to_rad(50),deg_to_rad(40)); var high:=Vector3(36.73486,56.1245,-62.41391)
	var heavy=g.enemy_factory.spawn_enemy("armored",high,g.get_node("Interceptors")); heavy.set_physics_process(false)
	heavy.visual.look_at(g._turret_position("main"),Vector3.UP,true);heavy._target_key="main"
	var host=g.enemy_factory; var n:int=host.get_child_count();heavy.attack_requested.emit(heavy)
	var hostile:int=host.get_child_count()-n;guns.cooldowns.main=0.0;guns._physics_process(1.0/60)
	var friendly:int=pool.get_child_count();print("UPPER hostile=", hostile," friendly=",friendly)
	check(hostile==0 and friendly==0,"neither side releases a round at the real upper stop")
	heavy.free()
	# Player is at the main gun's left stop. Side weapons must remain automatic;
	# set the short-range second socket up via the real loadout bridge.
	g.loadout_bridge.install("starboard",1,"rapid","gatling")
	g._turret_health.starboard_1=60.0; g._turret_health.starboard_0=80.0
	g._turret_health.dorsal_0=80.0; g._main_control=true; g._view_index=0
	g._aim_main_gun(deg_to_rad(g.main_yaw_limit_degrees),0.0)
	var side=g.enemy_factory.spawn_enemy("armored",Vector3(83,10,4),g.get_node("Interceptors"))
	side.set_physics_process(false); guns.cooldowns.starboard_0=0.0; guns.cooldowns.starboard_1=0.0
	guns._physics_process(1.0/60)
	var replies:=PackedStringArray()
	for shot in pool.get_children():
		var shield:float=side.shield_hp
		for i in 120:
			if shot.is_queued_for_deletion():break
			shot._physics_process(1.0/60)
		if side.shield_hp<shield:replies.append(shot.auto_source)
		shot.free()
	print("MANUAL_MAIN side_hits=",replies)
	check(replies.has("starboard_0") and replies.has("starboard_1") and is_equal_approx(g.main_yaw.rotation.y,deg_to_rad(g.main_yaw_limit_degrees)),"both right mounts hit without moving the manually held main")
	g.free();print("ARMORED_COUNTER_EDGE failures=",failures);quit(failures)
