extends SceneTree
var fails := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: fails += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	game.trial_auto_enabled = false
	root.add_child(game)
	await physics_frame
	var p = game.progression
	check(not p.is_variant_unlocked("anti_armor"), "anti armor initially locked")
	for i in range(3):
		p.start_wave()
		p.clear_wave()
	check(p.is_variant_unlocked("anti_armor"), "anti armor unlocks after 3 clears")
	game._equip_model("port", 0, "anti_armor")
	check(p.equipped("port") == "anti_armor" and game.loadout_bridge.config("port_0").has("armor_multiplier"), "refit installs distinct anti armor")
	p.wave_index = 4
	game._start_trial_battle()
	var enemy = null
	for e in game.get_node("Interceptors").get_children():
		if e.get_meta("enemy_kind") == "armored": enemy = e
	check(enemy != null, "real wave spawn")
	if enemy == null:
		game.queue_free()
		quit(1)
		return
	var initial: Vector3 = enemy.global_position
	await physics_frame
	await physics_frame
	check(enemy.global_position.distance_to(initial) > 0.001, "armored approaches slowly")
	enemy.set_physics_process(false)
	var cfg: Dictionary = game.loadout_bridge.config("port_0")
	var hp: float = enemy.hp
	var normal: Dictionary = cfg.duplicate()
	normal.erase("armor_multiplier")
	var origin: Vector3 = enemy.global_position + Vector3(0, 0, 20)
	game._spawn_variant_shots({"position":origin, "direction":Vector3.FORWARD}, normal, "")
	for i in range(10): await physics_frame
	var normal_loss: float = hp - enemy.hp
	hp = enemy.hp
	game._spawn_variant_shots({"position":origin, "direction":Vector3.FORWARD}, cfg, "")
	for i in range(10): await physics_frame
	var anti_loss: float = hp - enemy.hp
	check(normal_loss > 0.0 and anti_loss > normal_loss, "real projectiles hit armored: regular %.1f anti %.1f" % [normal_loss, anti_loss])
	var adapter = game.loadout_bridge.slots["port_0"].adapter
	adapter.sync_joints()
	var pose: Dictionary = adapter.muzzle_pose(0)
	enemy.global_position = pose.position + pose.direction * 45.0
	var auto = game.get_node("TrialAutoTurrets")
	hp = enemy.hp
	var fired: bool = auto._fire_at("port_0", enemy)
	for i in range(20): await physics_frame
	check(fired and enemy.hp < hp, "automatic anti armor fires and hits")
	game._sector = "port"
	game._slot = 0
	adapter.sync_joints()
	pose = adapter.muzzle_pose(0)
	enemy.global_position = pose.position + pose.direction * 45.0
	hp = enemy.hp
	var shot = game._fire_sub_gun()
	var fired_manual: bool = shot != null
	print("manual fired=", fired_manual, " enemy hp=", hp, " position=", enemy.global_position, " pose=", pose)
	for i in range(20): await physics_frame
	print("manual after hp=", enemy.hp)
	check(fired_manual and enemy.hp < hp, "manual anti armor fires and hits")
	print("RESULT failures=", fails)
	game.queue_free()
	await process_frame
	quit(1 if fails else 0)
