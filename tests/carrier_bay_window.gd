extends SceneTree
## Controlled position in the production seventh wave; use real mounts, AI, child registration and HUD.
const DT := 1.0 / 60.0
var failures := 0
var children := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok: failures += 1
func run() -> void:
	var game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	game.trial_auto_enabled = false
	game.progression.wave_index = 6
	game._start_trial_battle()
	var carrier
	for e in game.get_node("Interceptors").get_children():
		e.set_physics_process(false)
		if e.get_meta("enemy_kind", "") == "drone_carrier": carrier = e
	if carrier == null or not carrier.has_method("bay_ready"): quit(1); return
	game.enemy_factory.drone_spawned.connect(func(_e): children += 1)
	carrier.global_position = Vector3(64, 9, 7)
	for key in game._turret_health:
		if key not in ["main", "starboard_0"]: game._turret_health[key] = 0.0
	var start: Vector3 = carrier.global_position
	for i in 35: carrier._physics_process(DT)
	game._process(0.45)
	check(carrier.bay_is_opening() and children == 0 and carrier._bay_lamps[0].visible and not carrier._bay_lamps[2].visible and "右舷" in game._contacts and "母机正在开舱" in game._contacts and start.distance_to(carrier.global_position) > 1.0, "moving carrier opens its active release side before any child exists; bridge identifies opening")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/bay-bridge.png") == OK, "saved actual bridge viewport")
		var key := InputEventKey.new()
		key.keycode = KEY_3
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/bay-starboard.png") == OK, "saved right-side observation viewport")
	game.enemy_factory._on_support_attack(carrier)
	check(children == 0, "an early request cannot bypass preparation")
	game._apply_enemy_damage("starboard_0", 1000.0)
	carrier._physics_process(DT)
	game._process(0.45)
	check(not carrier.bay_is_opening() and not carrier._bay_lamps[0].visible and children == 0 and "母机正在开舱" not in game._contacts, "last covering side gun lost: cancel geometry and bridge notice without releasing")
	var resumed := 0
	var visible_ticks := 0
	for i in 3000:
		carrier._physics_process(DT)
		if carrier.bay_is_opening():
			visible_ticks += 1
			if resumed == 0: resumed = i + 1
		elif children == 0: visible_ticks = 0
		if children > 0: break
	print("BAY resumed_tick=", resumed, " uninterrupted_cue_ticks=", visible_ticks, " real_children=", children)
	check(resumed > 0 and visible_ticks >= floori(carrier.bay_seconds / DT) and children == 1 and not carrier.bay_is_opening(), "fresh full opening after return, then one registered child")
	for i in 1200:
		carrier._physics_process(DT)
		if carrier.bay_is_opening(): break
	check(carrier.bay_is_opening() and carrier._bay_lamps[2].visible and not carrier._bay_lamps[0].visible, "next preparation is on the opposite release side")
	carrier.take_trial_damage(99999.0)
	game.enemy_factory._on_support_attack(carrier)
	game._process(0.45)
	check(children == 1 and not carrier.bay_is_opening() and "母机正在开舱" not in game._contacts, "destroying carrier during the second opening prevents that child")
	game.free()
	print("CARRIER_BAY failures=", failures)
	quit(failures)
