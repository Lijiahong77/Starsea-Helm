extends SceneTree
# Graphical event injection, not physical OS input. Forced unlock and stationary targets.
var failures := 0
var assertions := 0
var g
var seen := {}
var counts := {}
var records := []
var current_target: Node3D
func check(ok: bool, label: String) -> void:
	assertions += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func mouse(button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	ev = InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	ev = InputEventKey.new()
	ev.keycode = code
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func move(dx: float, dy: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(dx, dy)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func boundary_shot(k: String, label: String) -> void:
	await create_timer(float(g.loadout_bridge.config(k).manual_fire_interval) + 0.05).timeout
	var a = g.loadout_bridge.slots[k].adapter
	a.sync_joints()
	var pose: Dictionary = a.muzzle_pose(0)
	var children: Array = g.get_node("TrialProjectiles").get_children()
	var before: int = children.size()
	mouse(MOUSE_BUTTON_LEFT)
	children = g.get_node("TrialProjectiles").get_children()
	var ok: bool = children.size() == before + 1
	if ok:
		var s = children[children.size() - 1]
		ok = s.global_position.distance_to(pose.position) < 0.01 and s.direction.dot(pose.direction) > 0.9999
	check(ok, k + " " + label + " shot matches world muzzle")
func collect() -> void:
	for s in g.get_node("TrialProjectiles").get_children():
		var id: int = s.get_instance_id()
		if seen.has(id) or s.auto_source.is_empty(): continue
		seen[id] = true
		var k: String = s.auto_source
		counts[k] = int(counts.get(k, 0)) + 1
		var a = g.loadout_bridge.slots[k].adapter
		a.sync_joints()
		var pose: Dictionary = a.muzzle_pose(0)
		var displacement: Vector3 = s.global_position - pose.position
		var lateral: float = (displacement - s.direction * displacement.dot(s.direction)).length()
		var target_dot: float = s.direction.dot((current_target.global_position - s.global_position).normalized())
		records.append({"slot": k, "lateral": lateral, "dot": s.direction.dot(pose.direction), "target_dot": target_dot})
func ticks(n: int) -> void:
	for i in range(n):
		await physics_frame
		collect()
func run() -> void:
	print("SETUP graphical event injection; forced crisis_cleared=4; all six point_defense; targets frozen/high HP")
	print("DISPLAY ", DisplayServer.get_name(), " RENDERER ", RenderingServer.get_video_adapter_name())
	var packed := load("res://features/gameplay/playable.tscn") as PackedScene
	if packed == null:
		print("FATAL scene missing")
		quit(1)
		return
	g = packed.instantiate()
	g.trial_auto_enabled = false
	root.add_child(g)
	await process_frame
	g.progression.crisis_cleared = 4
	for sector in ["port", "starboard", "dorsal"]:
		g._equip_model(sector, 1, "point_defense")
		check(g.loadout[sector][1] == "point_defense", sector + " forced-unlocked slot installed")
	key(KEY_SPACE)
	await physics_frame
	check(g._battle_state == "active", "space input starts wave")
	for enemy in g.get_node("Interceptors").get_children():
		enemy.set_physics_process(false)
		enemy.hp = 10000000.0
		enemy.global_position = Vector3(10000, 10000, 10000)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for sector in ["port", "starboard", "dorsal"]:
		key(KEY_2 if sector == "port" else KEY_3 if sector == "starboard" else KEY_4)
		for slot in range(2):
			if g._slot != slot: key(KEY_E)
			var k := "%s_%d" % [sector, slot]
			check(g._sector == sector and g._slot == slot, k + " selected via keyboard")
			mouse(MOUSE_BUTTON_RIGHT)
			check(g._main_control, k + " right button takeover")
			var center: float = g._yaw
			var pitch_before: float = g._pitch
			move(100, -50)
			check(absf(wrapf(g._yaw - center, -PI, PI)) > 0.15 and g._pitch - pitch_before > 0.05, k + " mouse motion turns yaw and pitch")
			var a = g.loadout_bridge.slots[k].adapter
			a.sync_joints()
			var pose: Dictionary = a.muzzle_pose(0)
			var before: int = g.get_node("TrialProjectiles").get_child_count()
			mouse(MOUSE_BUTTON_LEFT)
			var shots: Array = g.get_node("TrialProjectiles").get_children()
			var ok: bool = shots.size() == before + 1
			if ok:
				var s = shots[shots.size() - 1]
				ok = s.global_position.distance_to(pose.position) < 0.01 and s.direction.dot(pose.direction) > 0.9999
			check(ok, k + " left button shot world muzzle position/direction")
			# Keep each event below half turn to avoid wrap-around ambiguity.
			var prior: float = g._yaw
			for i in range(5): move(-300, 0)
			var lim: float = deg_to_rad(g.dorsal_yaw_limit_degrees if sector == "dorsal" else g.sub_yaw_limit_degrees)
			var reference: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][slot]][2]
			var ref: float = atan2(-reference.x, -reference.z)
			var diff: float = wrapf(g._yaw - ref, -PI, PI)
			if sector != "dorsal": check(absf(diff - lim) < 0.001, k + " positive yaw boundary")
			else: check(absf(wrapf(g._yaw - prior - 3.0, -PI, PI)) < 0.001, k + " full-circle positive rotation")
			await boundary_shot(k, "positive yaw")
			prior = g._yaw
			for i in range(10): move(300, 0)
			diff = wrapf(g._yaw - ref, -PI, PI)
			if sector != "dorsal": check(absf(diff + lim) < 0.001, k + " negative yaw boundary")
			else: check(absf(wrapf(g._yaw - prior + 6.0, -PI, PI)) < 0.001, k + " full-circle reverse rotation")
			await boundary_shot(k, "negative yaw")
			move(0, -1000)
			check(absf(g._pitch - deg_to_rad(g.sub_elevation_limit_degrees)) < 0.001, k + " elevation boundary")
			await boundary_shot(k, "elevation")
			move(0, 1000)
			check(absf(g._pitch + deg_to_rad(g.sub_depression_limit_degrees)) < 0.001, k + " depression boundary")
			await boundary_shot(k, "depression")
			mouse(MOUSE_BUTTON_RIGHT)
			check(not g._main_control, k + " right button releases")
			await process_frame
	# Isolate each pair, preserving each pair's automatic targeting and cooldown logic.
	var target = g.get_node("Interceptors").get_child(0)
	current_target = target
	var targets: Array = g.get_node("Interceptors").get_children()
	for i in range(3):
		var sector: String = ["port", "starboard", "dorsal"][i]
		var a = g.loadout_bridge.slots[sector + "_0"].adapter
		a.sync_joints()
		var reference: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][0]][2]
		targets[i].global_position = a.muzzle_pose(0).position + reference.normalized() * 65.0
	# Target identity is unambiguous only in the subsequent pair-isolated pass.
	g._turret_health["main"] = 0.0
	g.trial_auto_enabled = true
	g.get_node("TrialAutoTurrets").cooldowns.clear()
	await ticks(210)
	for sector in ["port", "starboard", "dorsal"]:
		for i in range(2):
			var k: String = "%s_%d" % [sector, i]
			check(int(counts.get(k, 0)) > 0, k + " fired in six-gun parallel run")
	g.trial_auto_enabled = false
	records.clear()
	for i in [1, 2]: targets[i].global_position = Vector3(10000, 10000, 10000)
	for sector in ["port", "starboard", "dorsal"]:
		g.trial_auto_enabled = false
		for k in g._turret_health: g._turret_health[k] = 0.0
		var k0: String = sector + "_0"
		var k1: String = sector + "_1"
		g._turret_health[k0] = 10000.0
		g._turret_health[k1] = 10000.0
		key(KEY_2 if sector == "port" else KEY_3 if sector == "starboard" else KEY_4)
		if g._slot != 0: key(KEY_E)
		var adapter = g.loadout_bridge.slots[k0].adapter
		adapter.sync_joints()
		var ref: Vector3 = g.VIEWS[g.SECTOR_VIEWS[sector][0]][2]
		target.global_position = adapter.muzzle_pose(0).position + ref.normalized() * 65.0
		g.get_node("TrialAutoTurrets").cooldowns.clear()
		counts.clear()
		g.trial_auto_enabled = true
		await ticks(210)
		check(int(counts.get(k0, 0)) > 0 and int(counts.get(k1, 0)) > 0, sector + " both independent automatic guns fired at controlled stationary target")
		for slot in range(2):
			if g._slot != slot: key(KEY_E)
			var selected: String = k0 if slot == 0 else k1
			var other: String = k1 if slot == 0 else k0
			mouse(MOUSE_BUTTON_RIGHT)
			check(g._main_control and g._slot == slot, selected + " takeover")
			var owned_count: int = counts.get(selected, 0)
			var other_count: int = counts.get(other, 0)
			await ticks(210)
			check(int(counts.get(selected, 0)) == owned_count and int(counts.get(other, 0)) > other_count, selected + " takeover pauses only selected gun")
			mouse(MOUSE_BUTTON_RIGHT)
			owned_count = counts.get(selected, 0)
			await ticks(210)
			check(int(counts.get(selected, 0)) > owned_count, selected + " resumes automatic after release")
	g.trial_auto_enabled = false
	for r in records:
		check(r.lateral < 0.1 and r.dot > 0.999, "%s automatic shot muzzle ray lateral=%.4f dot=%.5f" % [r.slot, r.lateral, r.dot])
		check(r.target_dot > 0.999, "%s automatic shot points toward stationary target dot=%.5f" % [r.slot, r.target_dot])
	print("AUTO_RECORDS ", records.size(), " ", records)
	print("RESULT assertions=", assertions, " failures=", failures)
	g.queue_free()
	await process_frame
	quit(failures)
