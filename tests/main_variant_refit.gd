extends SceneTree
## Drive the playable scene through ten real clear callbacks; kills are accelerated.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func run() -> void:
	var g = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	await process_frame
	if not g.has_method("equip_main_variant") or not g.progression.has_method("equip_main_variant"):
		print("FAIL fixed main variant refit API missing")
		quit(1)
		return
	var p = g.progression
	var selected := "standard"
	var sub_rewards := {6: "interference", 7: "area", 9: "anti_air"}
	var receipt_words := {5: "裂星", 6: "干扰", 7: "范围", 8: "装填 II", 9: "防空", 10: "聚束"}
	for n in range(1, 11):
		expect(p.main_variant == selected, "loadout before wave %d" % n)
		if n in [5, 10]:
			var locked := "starburst" if n == 5 else "beam"
			expect(not g.equip_main_variant(locked), "not unlocked at start of wave")
		if sub_rewards.has(n):
			expect(not p.is_variant_unlocked(sub_rewards[n]), "secondary not yet in inventory")
		g._start_trial_battle()
		expect(g._wave_active() and not g.equip_main_variant("standard") and not p.equip_main_variant("standard"), "combat locked")
		for enemy in g.get_node("Interceptors").get_children():
			enemy.take_trial_damage(100000.0)
		await process_frame
		expect(g._battle_state == "preparing" and p.crisis_cleared == n and p.main_variant == selected, "clear without replacement")
		expect(await preload("res://tests/voyage_arrival.gd").wait_for_dock(g), "automatic docking before refit")
		if receipt_words.has(n):
			print("CLEAR ", n, ": ", g._wave_reward_summary)
			expect(g.voyage_panel.reward.is_visible_in_tree() and g.voyage_panel.reward.text.contains(receipt_words[n]), "receipt after %d" % n)
		if n in [5, 10]:
			await key(KEY_B)
			var id := "starburst" if n == 5 else "beam"
			var button: Button = g._refit.find_child("Main_" + id, true, false)
			if not g._refit.visible or button == null or button.disabled:
				print("FAIL B did not expose unlocked " + id)
				quit(1)
				return
			if n == 5:
				var beam: Button = g._refit.find_child("Main_beam", true, false)
				expect(beam.disabled and beam.text.contains("10"), "locked beam explains gate")
			button.grab_focus()
			await key(KEY_ENTER)
			expect(p.main_variant == id and button.text.contains("已装"), "GUI equipped " + id)
			if n == 10 and OS.has_environment("MAIN_REFIT_CAPTURE") and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				expect(root.get_texture().get_image().save_png(OS.get_environment("MAIN_REFIT_CAPTURE")) == OK, "capture equipped menu")
			selected = id
			await key(KEY_ESCAPE)
		if sub_rewards.has(n):
			var id: String = sub_rewards[n]
			expect(p.is_variant_unlocked(id), "secondary now available")
			g._equip_model("port", 0, id)
			expect(p.equipped("port") == id and g.loadout_bridge.config("port_0") == p.variant_info(id), "secondary actually installed")
	expect(not g.equip_main_variant("") and not g.equip_main_variant("flak"), "cannot empty main or fit a secondary")
	expect(g.equip_main_variant("standard") and g.equip_main_variant("beam"), "free swap including back to standard")
	g._restart_playable()
	expect(p.main_variant == "standard" and not g.equip_main_variant("starburst") and not g.equip_main_variant("beam"), "restart standard and relock both")
	g.queue_free()
	await process_frame
	print("MAIN_VARIANT_REFIT failures=", failures)
	quit(failures)
