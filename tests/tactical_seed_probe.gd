extends SceneTree
func _initialize() -> void:
	var t = load("res://features/gameplay/tactical_waves.gd").new()
	var f = load("res://features/gameplay/factory.gd").new()
	if not t.has_method("begin_run") or not t.has_method("commit_selection"):
		print("FAIL seeded transactional selection API missing")
		f.free()
		quit(1)
		return
	var sequences := []
	for seed_value in [123, 123, 456]:
		t.begin_run(seed_value)
		var ids := []
		for wave in range(8, 25):
			var selected: Dictionary = t.resolve(wave, f, "", {"cleared_total": wave - 1})
			if selected.is_empty() or selected.get("legacy", true):
				print("FAIL selection ", wave, " ", t.error)
				f.free()
				quit(1)
				return
			if ids.size() > 0 and ids[-1] == selected.id:
				print("FAIL adjacent repeat ", wave)
				f.free()
				quit(1)
				return
			if selected.id != t.resolve(wave, f, "", {"cleared_total": wave - 1}).id:
				print("FAIL retry changed selection")
				f.free()
				quit(1)
				return
			ids.append(selected.id)
			t.commit_selection(selected)
		sequences.append(ids)
	print("SEED_TRIALS=", sequences)
	var ok: bool = sequences[0] == sequences[1] and sequences[0] != sequences[2]
	print("PASS seeded reproducibility and variety" if ok else "FAIL seeded reproducibility and variety")
	t.data.phases[0].pool = [{"id":"side_bomber", "weight":3}, {"id":"high_interceptor", "weight":1}]
	t.data.avoid_immediate_repeat = false
	var counts := {"side_bomber":0, "high_interceptor":0}
	for i in range(1000):
		t.begin_run(i)
		var pick: Dictionary = t.resolve(8, f)
		counts[pick.id] += 1
	print("WEIGHTED_1000_SEEDS=", counts)
	ok = ok and counts.side_bomber > 650 and counts.side_bomber < 850
	var saw_repeat := false
	for seed_value in range(40):
		t.begin_run(seed_value)
		var draw: Dictionary = t.resolve(8, f)
		t.commit_selection(draw)
		if t.resolve(8, f).id == draw.id: saw_repeat = true
	ok = ok and saw_repeat
	t.begin_run(123)
	var first: Dictionary = t.resolve(8, f)
	t.commit_selection(first)
	t.data.phases[0].pool = [{"id":first.id}, {"id":first.id}]
	t.data.avoid_immediate_repeat = true
	ok = ok and t.resolve(8, f).id == first.id
	t.data.sequence["8"] = "crossfire"
	ok = ok and t.resolve(8, f).id == "crossfire" and t.resolve(8, f, "high_interceptor").id == "high_interceptor"
	print("PASS weights, singleton and overrides" if ok else "FAIL weights, singleton or overrides")
	f.free()
	quit(0 if ok else 1)
