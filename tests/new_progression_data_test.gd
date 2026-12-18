extends SceneTree

var failures := 0

func _initialize() -> void:
	var script = load("res://features/progression/progression.gd")
	if script == null:
		printerr("FAIL progression module missing")
		quit(1)
		return
	var p = script.new()
	_check(p.compose(1).get("total") == 4, "wave 1")
	_check(p.compose(2).get("total") == 5, "wave 2")
	_check(p.compose(4).get("bomber") == 1, "bomber starts")
	_check(p.compose(100).get("total") == 20, "wave cap")
	_check(not p.equip("port", "gatling"), "locked variant")
	_check(p.start_wave().get("total") == 4, "start first wave")
	_check(p.clear_wave(), "clear first")
	_check(not p.is_variant_unlocked("gatling"), "rapid remains locked after one clear")
	_check(not p.equip("port2", "flak"), "locked slot")
	_check(p.start_wave().get("total") == 5, "start second wave")
	_check(p.clear_wave(), "clear second")
	_check(p.is_variant_unlocked("gatling") and p.equip("port", "gatling"), "equip rapid after second clear")
	_check(p.is_slot_unlocked("port2") and p.equipped("port2") == "", "new slot empty")
	_check(p.equip("port2", "flak"), "equip new slot")
	_check(not p.equip("main", "lance"), "main fixed")
	_check(not p.equip("port", "heavy") and not p.equip("port", "anti_armor"), "undecided types not aliased")
	_check(not p.variant_info("heavy").is_empty() and p.variant_info("anti_armor").is_empty(), "heavy data distinct; anti armor belongs to integration adapter")
	_check(p.start_wave().get("total") == 6, "third wave")
	_check(p.exit_battle(), "abort wave")
	_check(p.cleared_total == 2 and p.crisis_cleared == 2, "abort does not clear")
	p.restart_run()
	_check(p.wave_index == 0 and p.crisis_cleared == 0 and p.cleared_total == 2, "restart preserves unlock progress")
	_check(p.equipped("port") == "gatling" and p.is_slot_unlocked("port2"), "restart retains loadout")
	_check(p.start_wave().get("total") == 4, "restart wave one")
	_check(not p.equip("port", "flak"), "cannot equip during battle")
	_check(p.clear_wave(), "clear after restart")
	_check(p.is_variant_unlocked("lance") and p.is_slot_unlocked("starboard2"), "cumulative unlock at three")
	var fresh: Array = p.consume_fresh_unlocks()
	_check(fresh.has({"kind": "variant", "id": "lance"}) and fresh.has({"kind": "slot", "id": "starboard2"}), "new unlocks")
	_check(p.consume_fresh_unlocks().is_empty(), "unlock announcements consumed")
	_check(p.variant_info("lance").get("projectile_damage") == 54, "lance data independent")
	var copied: Dictionary = p.variant_info("lance")
	copied["projectile_damage"] = 0
	_check(p.variant_info("lance").get("projectile_damage") == 54, "variant copy isolated")
	_check(not p.clear_wave(), "duplicate clear rejected")
	print("new progression failures: ", failures)
	quit(1 if failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL ", label)
