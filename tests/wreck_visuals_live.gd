extends SceneTree
const BOW := "res://art_v01/wrecks/wreck_bow_main.glb"
const SUB := "res://art_v01/wrecks/wreck_secondary.glb"
var g
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func ck(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func visible_wrecks(base: Node, source: String) -> Array:
	var found := []
	for n: Node3D in base.find_children("*", "Node3D", true, false):
		if n.scene_file_path == source and n.is_visible_in_tree(): found.append(n)
	return found
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	g = current_scene
	if not g.checkpoint.path.contains("station-checkpoint-tests"):
		quit(2); return
	# Controlled unlocks only; real installation, damage, clear, service and restart.
	for i in 4:
		g.progression.start_wave(); g.progression.clear_wave()
	var bases := {"main": g.main_yaw.get_parent()}
	var originals := {}
	var legacy := {}
	for key: String in g.loadout_bridge.slots:
		var a = g.loadout_bridge.slots[key].adapter
		bases[key] = a.original_base
		if not a.model:
			ck(not a.original_base.is_visible_in_tree() and visible_wrecks(a.original_base, SUB).is_empty(), "Empty socket " + key)
		var parts := key.split("_")
		g._equip_model(parts[0], int(parts[1]), "rapid")
		ck(a.model_id == "rapid", "Fixture installed " + key)
	for key: String in bases:
		originals[key] = []; legacy[key] = []
		for mesh: MeshInstance3D in bases[key].find_children("*", "MeshInstance3D", true, false):
			if mesh.layers and mesh.is_visible_in_tree(): originals[key].append(mesh)
			elif mesh.layers == 0: legacy[key].append(mesh)
		ck(not originals[key].is_empty(), "Intact meshes " + key)
	ck(originals.main.size() == 66, "Fixed, yaw and pitch bow pieces captured")
	g._start_trial_battle()
	g.process_mode = Node.PROCESS_MODE_DISABLED # Stop AI while recording controlled states.
	await view("intact", "starboard_1", 1, bases.starboard_1)
	for key: String in bases:
		g._apply_enemy_damage(key, 1); g._apply_jam(key)
		ck(g._turret_health[key] > 0 and g.is_turret_jammed(key), "Survived and jammed " + key)
		ck(visible_wrecks(bases[key], BOW if key == "main" else SUB).is_empty(), "Damage/jam not a wreck " + key)
	for key: String in bases:
		if key == "port_0": continue # A survivor is required to reach the service stop.
		g._apply_enemy_damage(key, 99999); check_loss(key, bases, originals, legacy)
	await view("lost", "starboard_1", 1, bases.starboard_1)
	await view("lost", "main", 3, bases.main)
	for enemy in g.get_node("Interceptors").get_children(): enemy.take_trial_damage(999999)
	g._advance_transit()
	check_loss("main", bases, originals, legacy)
	g._advance_transit()
	ck(g.voyage_phase == "docked", "Production dock service")
	# Berth hides the combat ship: check local restoration here and actual draw on departure.
	for key: String in bases:
		ck(g._turret_health[key] > 0 and visible_wrecks(bases[key], BOW if key == "main" else SUB).is_empty(), "Repaired " + key)
		for mesh in originals[key]: ck(mesh.layers != 0 and mesh.visible, "Same repaired mesh " + key)
		for mesh in legacy[key]: ck(mesh.layers == 0, "Legacy stays suppressed " + key)
	g._equip_model("starboard", 1, "")
	ck(not bases.starboard_1.is_visible_in_tree() and not g._turret_health.has("starboard_1"), "Genuine removal")
	g._equip_model("starboard", 1, "point_defense")
	ck(g.loadout_bridge.slots.starboard_1.adapter.model_id == "point_defense", "Replacement fitted")
	g._start_trial_battle()
	for key: String in bases:
		if key == "starboard_1": continue # Replaced at berth; these old mesh references are no longer live.
		for mesh in originals[key]: ck(mesh.is_visible_in_tree(), "Repaired gun visible after departure " + key)
	for key: String in bases: g._apply_enemy_damage(key, 99999)
	for key: String in bases: ck(visible_wrecks(bases[key], BOW if key == "main" else SUB).size() == 1, "Simultaneous loss " + key)
	ck(g._battle_state == "defeat", "Final loss uses normal defeat")
	g._restart_playable()
	for key: String in bases: ck(visible_wrecks(bases[key], BOW if key == "main" else SUB).is_empty(), "Reset removes wreck " + key)
	change_scene_to_file("res://features/test_bench/arena.tscn"); await scene_changed
	var arena = current_scene
	ck(arena.begin({"wave": -3}), "Controlled single-survivor arena")
	ck(visible_wrecks(arena, SUB).is_empty() and visible_wrecks(arena, BOW).is_empty() and arena.checkpoint.path.is_empty(), "F2 suppressions never produce wrecks or saves")
	print("WRECK_VISUAL_FAILURES=", failures)
	quit(failures)

func check_loss(key: String, bases: Dictionary, originals: Dictionary, legacy: Dictionary) -> void:
	var found := visible_wrecks(bases[key], BOW if key == "main" else SUB)
	ck(found.size() == 1, "Exactly one delivered wreck: " + key)
	if found.size() == 1:
		var model: Node3D = bases[key].get_node("BowArt") if key == "main" else g.loadout_bridge.slots[key].adapter.model
		ck(found[0].global_transform.is_equal_approx(model.global_transform), "Seated on actual shoe " + key)
	for mesh in originals[key]: ck(mesh.layers == 0 or not mesh.is_visible_in_tree(), "Intact gun hidden " + key)
	for mesh in legacy[key]: ck(mesh.layers == 0, "Old rig masked " + key)

func view(state: String, key: String, seat: int, base: Node3D) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("WRECK_OUT").is_empty(): return
	g._set_view(seat)
	# Aim the real seat camera; keep its origin, FOV, cull mask and normal HUD.
	g.camera.look_at(base.global_position + Vector3.UP * 0.65)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(OS.get_environment("WRECK_OUT").path_join("seat%d-%s-%s.png" % [seat, key, state])) == OK, "Actual seat capture")
