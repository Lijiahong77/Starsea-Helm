extends SceneTree
var failures := 0
var shots: Array = []
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1
func on_shot(shot: Node3D, enemy: Node3D) -> void:
	if enemy.get_meta("enemy_kind") == "jammer": shots.append(shot)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.trial_auto_enabled = false
	game.progression.wave_index = 6
	game.enemy_factory.projectile_spawned.connect(on_shot)
	game._start_trial_battle()
	check(game._battle_state == "active", "real wave started")
	var jammer: Node3D
	var carrier: Node3D
	for e in game.get_node("Interceptors").get_children():
		e.set_physics_process(false)
		if e.get_meta("enemy_kind") == "jammer": jammer = e
		if e.get_meta("enemy_kind") == "drone_carrier": carrier = e
	check(jammer != null and carrier != null, "mixed wave spawns both supports")
	if jammer == null or carrier == null:
		quit(1); return
	var release = carrier.find_child("Drone_Release_L", true, false)
	var muzzle = jammer.find_child("Jammer_Muzzle", true, false)
	check(release != null and muzzle != null and carrier.find_child("Drone_Release_R", true, false) != null, "all imported markers present")
	if release == null or muzzle == null:
		quit(1); return
	# This probe launches the v01 integration, not the retired whitebox models.
	# Check the delivery's art coordinates, independent of the visual pivot offset.
	var jammer_art:Node3D=jammer.visual.get_node("ArtV01")
	var carrier_art:Node3D=carrier.visual.get_node("ArtV01")
	check(jammer_art.scene_file_path.ends_with("/enemy_jammer.glb") and jammer_art.to_local(muzzle.global_position).distance_to(Vector3(0,2.18,7.20))<0.001,"v01 jammer emitter in art coordinates")
	for side in ["L","R"]:
		var port:Node3D=carrier.find_child("Drone_Release_"+side,true,false)
		var expected:=Vector3(-4.327 if side=="L" else 4.327,1.858,7.45)
		check(carrier_art.scene_file_path.ends_with("/enemy_drone_carrier.glb") and carrier_art.to_local(port.global_position).distance_to(expected)<0.001,"v01 physical exit "+side)
	carrier.rotation.y = 0.6
	var initial: int = game._alive.size()
	for tick in 2400:
		carrier._physics_process(1.0 / 60.0)
		if carrier.launched > 0: break
	var spawn_at: Vector3 = release.global_position
	var drone: Node3D
	for e in game.get_node("Interceptors").get_children():
		if e.has_meta("drone_surrogate"): drone = e
	check(drone != null and drone.global_position.distance_to(spawn_at) < 0.001 and game._alive.size() == initial + 1, "transformed release position and synchronous wave accounting")
	if drone == null: quit(1); return
	drone.set_physics_process(false)
	var key := "main"
	var target: Vector3 = game._turret_position(key)
	jammer._target_key = key
	jammer.visual.look_at(target, Vector3.UP, true)
	game.enemy_factory._on_support_attack(jammer)
	check(shots.size() == 1, "jammer emits projectile")
	if shots.size() != 1: quit(1); return
	var shot: Node3D = shots[0]
	shot.set_physics_process(false)
	check(shot.global_position.distance_to(muzzle.global_position) < 0.001 and shot.direction.dot(muzzle.global_basis.z.normalized()) > 0.999, "projectile originates from muzzle +Z")
	var hp: float = game._turret_health[key]
	shot.direction = Vector3.UP
	shot._physics_process(4.1)
	check(not game.is_turret_jammed(key) and game._turret_health[key] == hp, "miss causes no jam or damage")
	game.enemy_factory._on_support_attack(jammer)
	shot = shots.back()
	shot.set_physics_process(false)
	shot.direction = (target - shot.global_position).normalized()
	shot._physics_process(4.0)
	check(game.is_turret_jammed(key) and game._turret_health[key] == hp and game._jam_cues.has(key), "hit jams only target without damage and shows cue")
	check(not game.is_turret_jammed("port_0"), "other mount unaffected")
	game.trial_auto_enabled = true
	game.get_node("TrialAutoTurrets").cooldowns[key] = 0.75
	game.get_node("TrialAutoTurrets")._physics_process(0.5)
	check(is_equal_approx(game.get_node("TrialAutoTurrets").cooldowns[key], 0.5), "jam slows automatic fire timer instead of stopping it")
	game.trial_auto_enabled = false
	game._manual_cooldowns.clear()
	check(game._fire_main_gun() != null, "jammed main gun remains manually usable")
	game._process(float(game.progression.support_trial.jammer_duration) + 0.1)
	check(not game.is_turret_jammed(key) and not game._jam_cues.has(key), "jam expires")
	for e in game.get_node("Interceptors").get_children().duplicate():
		if e != drone and is_instance_valid(e): e.take_trial_damage(99999.0)
	check(game._battle_state == "active" and game._alive.size() == 1 and is_instance_valid(drone), "drone survives carrier and blocks wave clear")
	drone.take_trial_damage(99999.0)
	check(game._battle_state == "preparing" and game._alive.is_empty(), "last drone clears wave")
	check(game.last_damage_report[key].status == "jammed" and game.last_damage_report[key].end_hp == hp and not game.last_damage_report.port_0.jammed, "confirmed physical hit remains in clear report after expiry; no fake hull damage")
	game._restart_playable()
	check(game._alive.is_empty() and game.get_node("Interceptors").get_child_count() == 0, "restart removes enemies")
	game.queue_free()
	await process_frame
	quit(failures)
