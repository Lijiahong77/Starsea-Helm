extends SceneTree
const BRIDGE = preload("res://features/loadout/loadout_bridge.gd")
var failures := 0
func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL ", label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene = (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var bridge = BRIDGE.new()
	scene.add_child(bridge)
	check(bridge.setup(scene.get_node("Ship")), "bind")
	for pair in [["point_defense", "flak"], ["rapid", "gatling"], ["lance", "interference"], ["heavy", "heavy"]]:
		check(bridge.install("port", 0, pair[0], pair[1]), "install " + pair[0])
		var a = bridge.slots["port_0"].adapter
		a.original_yaw.rotation.y = 0.7
		a.original_pitch.rotation.x = 0.2
		for i in range(a.muzzles.size()):
			check(bridge.prepare_legacy_fire("port_0", i, 10, true), "prepare")
			var pose: Dictionary = a.muzzle_pose(i)
			scene._sector = "port"
			scene._slot = 0
			var shot: Node3D = scene._fire_sub_gun()
			check(shot.global_position.distance_to(pose.position) < 0.0001 and shot.direction.dot(pose.direction) > 0.9999, "real shot")
			shot.queue_free()
		check(bridge.prepare_fire("port_0", 0, 0.0, true).is_empty(), "destroyed")
		check(bridge.prepare_fire("port_0", 0, 1.0, false).is_empty(), "inactive")
	var auto_script = load("res://features/loadout/auto_bridge.gd")
	check(auto_script != null, "auto script parse")
	if auto_script != null:
		var old = scene.get_node("TrialAutoTurrets")
		old.set_physics_process(false)
		var auto = auto_script.new()
		auto.trial = scene
		auto.bridge = bridge
		scene.add_child(auto)
		bridge.install("port", 0, "rapid", "gatling")
		scene._battle_state = "active"
		scene._turret_health["port_0"] = 80.0
		var target = scene.get_node("Interceptors").get_child(0)
		target.set_physics_process(false)
		var a = bridge.slots["port_0"].adapter
		target.global_position = a.original_yaw.global_position + Vector3(-50, 0, -10)
		var count: int = scene.get_node("TrialProjectiles").get_child_count()
		check(auto._fire_at("port_0", target), "automatic fire")
		var shot = scene.get_node("TrialProjectiles").get_child(count)
		var pose: Dictionary = a.muzzle_pose(0)
		check(shot.global_position.distance_to(pose.position) < 0.0001 and shot.direction.dot(pose.direction) > 0.9999, "auto pose")
		scene._turret_health["port_0"] = 0.0
		check(not auto._fire_at("port_0", target), "destroyed auto blocked")
	check(bridge.uninstall("port", 0), "uninstall")
	# Heavy has its own playable configuration. Unmapped and retired pairs must not arm an empty mount.
	for pair in [["heavy", ""], ["lance", "lance"], ["anti_armor", ""], ["anti_armor", "lance"]]:
		check(not bridge.install("port", 0, pair[0], pair[1]), "reject unsupported pair " + str(pair))
		check(bridge.slots.port_0.adapter.model_id.is_empty() and bridge.config("port_0").is_empty(), "rejection does not install a model or config")
		check(bridge.prepare_fire("port_0", 0, 1.0, true).is_empty(), "unconfigured mount cannot fire")
	print("NEW_LOADOUT_BRIDGE failures=", failures)
	scene.queue_free()
	quit(failures)
