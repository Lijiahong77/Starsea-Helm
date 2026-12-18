extends SceneTree
# One installed right gun; real physics, normal reloads, immobile factory armored targets.
# --headless --fixed-fps 60 --script res://tests/surviving_starboard_auto.gd [-- rapid]
const KEY := "starboard_0"
const LOST := ["port_0", "port_1", "dorsal_0"]
var g
var a
var failures := 0
var shots: Array = []
var hits: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FAIL ", msg)
		failures += 1

func rot() -> Vector2:
	return Vector2(a.yaw_joint.rotation.y, a.pitch_joint.rotation.x)

func key_event(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	g._input(ev)

func run() -> void:
	g = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	if not g.has_method("_spawn_wave_member") or not is_instance_valid(g.loadout_bridge):
		print("FAIL integration missing"); quit(1); return
	g.progression.crisis_cleared = 4 # allow the second port slot
	g._equip_model("port", 1, "point_defense")
	if OS.get_cmdline_user_args().has("rapid"): g._equip_model("starboard", 0, "rapid")
	key_event(KEY_SPACE)
	g._remove_enemies()
	key_event(KEY_4) # lose dorsal while observing, not on the bridge
	for k in LOST: g._apply_enemy_damage(k, 1000.0)
	g._apply_enemy_damage(KEY, float(g._turret_health[KEY]) - 60.0)
	a = g.loadout_bridge.slots[KEY].adapter
	var hp := {"main": 200.0, "port_0": 0.0, "port_1": 0.0, "dorsal_0": 0.0, "starboard_0": 60.0}
	check(g._turret_health == hp and g._wave_active() and not g._main_control, "fixture HP, wave, control")
	print("AUTO=",g.get_node("TrialAutoTurrets").get_script().resource_path," MODEL=",a.model_id," HP=",g._turret_health," OBS=",g._view_index," HINT=",g.instructions.text," STATUS=",g._battle_status.text)
	for k in LOST:
		var model = g.loadout_bridge.slots[k].adapter.model
		var visible_meshes := 0
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree(): visible_meshes += 1
		print("LOST_MESHES ", k, "=", visible_meshes)
	# node enters before producer sets position; its source/direction already exist.
	g.get_node("TrialProjectiles").child_entered_tree.connect(func(s): shots.append([s.auto_source,s.direction]))
	var limit: float = g.loadout_bridge.config(KEY).range
	await sample("yaw_out", -155, 10, 65, false)
	await sample("pitch_out", -100, 48, 65, false)
	await sample("range_out", -100, 10, limit + 10, false)
	await sample("legal_observe_dorsal", -100, 10, 65, true)
	var prior := rot()
	key_event(KEY_3)
	check(g._view_index == 2 and not g._main_control and rot().distance_to(prior) < 0.0001,"switch to right observer preserves aim")
	await sample("legal_observe_starboard", -115, 22, 65, true)
	# Dummy input does not supply physical mouse capture. Drive just the camera writer
	# while the gun is waiting for the next shot; allow normal visual sync to run.
	var held := rot()
	var muzzle_dir: Vector3 = a.muzzle_pose(0).direction
	var camera_before: Vector3 = -g.camera.global_basis.z
	g._yaw += 0.6
	g._pitch += 0.15
	g._apply_rotation()
	await process_frame
	await process_frame
	var camera_turn := rad_to_deg(camera_before.angle_to(-g.camera.global_basis.z))
	var muzzle_turn := rad_to_deg(muzzle_dir.angle_to(a.muzzle_pose(0).direction))
	print("OBSERVER camera_turn_deg=", camera_turn, " muzzle_turn_deg=", muzzle_turn)
	check(camera_turn > 20.0 and muzzle_turn < 0.01 and held.distance_to(rot()) < 0.0001,"observer camera rotation does not write right joints")
	check(g._turret_health == hp and not g._main_control,"ownership and health preserved")
	print("SURVIVING_STARBOARD failures=", failures)
	g.queue_free(); await process_frame; quit(failures)

func sample(label: String, yaw: float, pitch: float, dist: float, legal: bool) -> void:
	shots.clear(); hits.clear()
	var before := rot()
	var view: Transform3D = g.camera.global_transform
	var dir := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)) * Vector3.FORWARD
	var pos: Vector3 = a.muzzle_pose(0).position + dir * dist
	if not g._spawn_wave_member("armored", pos, 1.0, "", ""):
		check(false,"factory armored"); return
	var enemy = g.get_node("Interceptors").get_children().back()
	enemy.set_physics_process(false)
	enemy.shield_impact.connect(func(left, _broken, source): hits.append([source,left]))
	var hp: float = enemy.hp
	for i in range(210): await physics_frame
	var pose: Dictionary = a.muzzle_pose(0)
	var dot_target: float = pose.direction.dot((pos - pose.position).normalized())
	print(label," yaw/pitch/dist=",Vector3(yaw,pitch,dist)," shots=",shots," hits=",hits," shield=",enemy.shield_hp," joint_deg=",before * 180/PI," -> ",rot()*180/PI," muzzle_dot=",dot_target)
	check(view.is_equal_approx(g.camera.global_transform) and not g._main_control and hp == enemy.hp,label + " camera/body unchanged")
	if legal:
		check(not shots.is_empty() and hits.size()==shots.size() and enemy.shield_hp < 60.0 and dot_target > 0.999 and before.distance_to(rot()) > 0.1,label + " aimed at target and hit shield")
		for shot in shots: check(shot[0] == KEY and shot[1].dot(pose.direction)>0.999,label+" real right muzzle")
		for hit in hits: check(hit[0]==KEY,label+" right source")
	else:
		check(shots.is_empty() and hits.is_empty() and enemy.shield_hp == 60 and before.distance_to(rot()) < 0.0001,label+" no rotation/fire/damage")
	g._remove_enemies()
