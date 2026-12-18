extends SceneTree
## Exercise the live flight and emitter at 60 Hz, without other actors killing the subject.
const DT := 1.0 / 60.0
var game
var guns
var watching: Node3D
var clock := 0.0
var attacks := 0
var illegal := 0
var first_attack := -1.0
var last_round: Node3D
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", message)

# Independent of the flight controller and the recovery waypoint predictor.
func covered(subject: Node3D) -> bool:
	for key in game._turret_health:
		if game._turret_health[key] <= 0.0: continue
		var origin: Vector3 = game.main_muzzle.global_position
		var reach: float = game.trial_auto_range
		if key != "main":
			var cfg: Dictionary = game.loadout_bridge.config(key)
			if cfg.is_empty(): continue
			var adapter = game.loadout_bridge.slots[key].adapter
			adapter.sync_joints()
			origin = adapter.muzzle_pose(0).position
			reach = cfg.range
		var ray := subject.global_position - origin
		if ray.length() <= reach and not guns._aim_angles(key, ray).is_empty(): return true
	return false

func observe() -> void:
	attacks += 1
	if not covered(watching): illegal += 1
	if first_attack < 0.0: first_attack = clock

func on_round(shot: Node3D, source: Node3D) -> void:
	if source == watching:
		last_round = shot
		observe()

func on_launch(_drone: Node3D) -> void: observe()

func stage(kind: String, start: Vector3, right: bool) -> void:
	for actor in game.get_node("Interceptors").get_children(): actor.free()
	for shot in game.enemy_factory.get_children(): shot.free()
	for key in game._turret_health:
		game._turret_health[key] = 80.0 if key == "main" or (right and key == "starboard_0") else 0.0
	game._manual_cooldowns.clear()
	watching = game.enemy_factory.spawn_enemy(kind, start, game.get_node("Interceptors"))
	attacks = 0
	illegal = 0
	clock = 0.0
	first_attack = -1.0
	last_round = null

func trace_return(kind: String, right: bool) -> void:
	stage(kind, Vector3(-65, 12, 60), right)
	check(not covered(watching), kind + " starts in blind side/rear")
	var entry := -1.0
	var visible := 0.0
	var longest := 0.0
	var max_step := 0.0
	var manual_round: Node3D
	var attempted := false
	var check_manual := kind == "armored" and not right
	var hull_bounds := AABB(Vector3(-10.88,-4.71,-18.8), Vector3(22.27,11.56,37.31)).grow(watching.hit_radius)
	var crossed := false
	for tick in 2400:
		clock = (tick + 1) * DT
		var before := watching.global_position
		watching._physics_process(DT)
		max_step = maxf(max_step, before.distance_to(watching.global_position))
		if hull_bounds.intersects_segment(before, watching.global_position): crossed = true
		if covered(watching):
			if entry < 0.0: entry = clock
			visible += DT
			longest = maxf(longest, visible)
		else: visible = 0.0
		if check_manual and not attempted and visible >= 0.5:
			attempted = true
			for aim in 3:
				var direction: Vector3 = watching.global_position - game.main_muzzle.global_position
				var angles: Dictionary = guns._aim_angles("main", direction)
				if not angles.is_empty(): game._aim_main_gun(angles.yaw, angles.pitch)
			manual_round = game._fire_main_gun()
		if is_instance_valid(manual_round) and not manual_round.is_queued_for_deletion(): manual_round._physics_process(DT)
	print("FLIGHT kind=%s right=%s entry=%.2f first_attack=%.2f longest_window=%.2f attacks=%d blind=%d max_step=%.3f crossed=%s" % [kind, right, entry, first_attack, longest, attacks, illegal, max_step, crossed])
	check(entry > 0.0 and entry < 18.0 and longest >= 1.5 and first_attack - entry >= 1.45 and attacks > 0 and illegal == 0 and max_step <= 0.4 and not crossed, kind + " legal attacks after sustained physical return")
	if check_manual:
		print("MANUAL shield=", watching.shield_hp, " / ", watching.shield_max)
		check(attempted and watching.shield_hp < watching.shield_max, "auto disabled: actual manual round hits the returning heavy")

func lost_mount() -> void:
	stage("armored", Vector3(68, 10, 12), true)
	watching._target_key = "main"
	watching._physics_process(DT)
	if not is_instance_valid(last_round): check(false, "legal opening round exists"); return
	var opening := last_round
	game._apply_enemy_damage("starboard_0", 1000.0)
	watching.attack_requested.emit(watching)
	check(not covered(watching) and attacks == 1 and not opening.is_queued_for_deletion(), "loss of only covering mount immediately suppresses new emission, not the existing round")
	var hp: float = game._turret_health.main
	for i in 150:
		if opening.is_queued_for_deletion(): break
		opening._physics_process(DT)
	check(game._turret_health.main < hp, "previously legal shot still lands against main")
	for i in 1500:
		watching._physics_process(DT)
		if attacks > 1: break
	check(covered(watching) and attacks > 1 and illegal == 0, "redirects into surviving main arc and resumes")

func released_child() -> void:
	stage("drone_carrier", Vector3(68, 10, 12), true)
	for tick in 240:
		watching._physics_process(DT)
		if watching.launched > 0: break
	var child := game.get_node("Interceptors").get_child(-1) as Node3D
	if not child.has_meta("drone_surrogate"): check(false, "actual release"); return
	watching = child
	game._apply_enemy_damage("starboard_0", 1000.0)
	attacks = 0
	illegal = 0
	var began_blind := not covered(child)
	for i in 2400:
		child._physics_process(DT)
		if attacks > 0: break
	check(began_blind and attacks > 0 and illegal == 0, "actual released child returns and fires through its own legal interceptor path")

func stationary_range() -> void:
	var arena = load("res://features/test_bench/arena.tscn").instantiate()
	root.add_child(arena)
	var settings := {"wave": 0, "weapon": "standard", "growth": 0, "auto_fire": false, "stationary": true, "count": 1, "distance": 55.0, "enemy": "armored"}
	if not arena.begin(settings): check(false, "stationary bench setup"); arena.free(); return
	var target: Node3D = arena.sample
	var before := target.global_position
	var shield: float = target.shield_hp
	check(arena._fire_main_gun() != null, "manual round emitted with automatic fire disabled")
	for i in 180: await physics_frame
	check(target.global_position.is_equal_approx(before) and target.shield_hp < shield, "stationary bench target stays still and takes real manual damage")
	arena.free()

func run() -> void:
	game = load("res://features/gameplay/playable.tscn").instantiate()
	root.add_child(game)
	guns = game.get_node("TrialAutoTurrets")
	if not guns.has_method("can_counter_from") or not guns.has_method("counter_waypoints"):
		print("BLOCKED: real counter-fire geometry API missing")
		quit(2)
		return
	game.trial_auto_enabled = false
	game._start_trial_battle()
	if not game._wave_active(): quit(2); return
	game._remove_enemies()
	game.enemy_factory.projectile_spawned.connect(on_round)
	game.enemy_factory.drone_spawned.connect(on_launch)
	for kind in ["armored", "jammer", "drone_carrier", "interceptor", "bomber"]: trace_return(kind, false)
	trace_return("armored", true)
	lost_mount()
	released_child()
	game.free()
	await stationary_range()
	print("COUNTER_RETURN failures=", failures)
	quit(failures)
