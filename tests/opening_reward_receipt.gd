extends SceneTree
const Dock := preload("res://tests/voyage_arrival.gd")
## Controlled receipts, not a difficulty test: use the real clear path with accelerated kills.
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1

func run() -> void:
	var g = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	await process_frame
	if not g.has_method("_finish_trial_wave"):
		quit(1)
		return
	var expected := [["已生效", "装填"], ["已入库，未装配", "速射", "左舷 2 号", "空槽"], ["已生效", "弹速", "右舷 2 号", "空槽"], ["已入库，未装配", "重炮", "顶部 2 号", "空槽"]]
	for i in expected.size():
		g._start_trial_battle()
		expect(g._wave_active() and g._wave_reward_summary == "", "no receipt during battle")
		for enemy in g.get_node("Interceptors").get_children():
			enemy.take_trial_damage(100000.0)
		await process_frame
		if not await Dock.wait_for_dock(g):
			expect(false, "no visible dock console at stop " + str(i + 1)); quit(failures); return
		var receipt: String = g._wave_reward_summary
		print("CLEAR ", i + 1, ": ", receipt)
		expect(g._battle_state == "preparing" and g.progression.crisis_cleared == i + 1, "actual clear")
		for token in expected[i]:
			expect(receipt.contains(token), "missing " + str(token))
		expect(not receipt.is_empty() and Dock.below(Dock.labels(g.dock_console.side), "本段所得") == receipt, "actual reward printed under the visible berth's reward heading")
		expect(g.loadout.port == ["point_defense", ""] and g.loadout.starboard == ["point_defense", ""] and g.loadout.dorsal == ["point_defense", ""], "no auto-equip")
	g._restart_playable()
	expect(g._wave_reward_summary == "" and not g.instructions.text.contains("新型号"), "no stale receipt after restart")
	g.queue_free()
	await process_frame
	print("OPENING_REWARD_RECEIPT failures=", failures)
	quit(failures)
