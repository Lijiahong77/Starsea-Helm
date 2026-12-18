extends SceneTree
## Independent observable check: no using the game's fairness predicate as the oracle.
var scene
var safe_shots := 0
var blind_shots := 0
var first_legal := -1
var now := 0
func _initialize(): run.call_deferred()
func has_geometric_reply(enemy: Node3D) -> bool:
	var control = scene.get_node("TrialAutoTurrets")
	for key in scene._turret_health:
		if scene._turret_health[key]<=0: continue
		var origin: Vector3
		var reach: float
		if key == "main":
			origin=scene.main_muzzle.global_position; reach=scene.trial_auto_range
		else:
			var cfg: Dictionary=scene.loadout_bridge.config(key)
			if cfg.is_empty(): continue
			var adapter=scene.loadout_bridge.slots[key].adapter
			adapter.sync_joints(); origin=adapter.muzzle_pose(0).position; reach=cfg.range
		var ray: Vector3=enemy.global_position-origin
		if ray.length()<=reach and not control._aim_angles(key,ray).is_empty(): return true
	return false
func fired(_shot: Node3D, enemy: Node3D):
	if has_geometric_reply(enemy): safe_shots+=1
	else: blind_shots+=1
func run():
	var failures:=0
	for preset in [-2,-3]:
		scene=load("res://features/test_bench/arena.tscn").instantiate(); root.add_child(scene)
		if not scene.begin({"wave":preset}): quit(1); return
		safe_shots=0; blind_shots=0; first_legal=-1
		scene.enemy_factory.projectile_spawned.connect(fired)
		for i in 2400:
			now=i
			await physics_frame
			if not scene._wave_active() or not is_instance_valid(scene.sample): break
			if first_legal<0 and has_geometric_reply(scene.sample): first_legal=i
			if safe_shots>0 and i-first_legal>180: break
		print("PRESET ",preset," ticks=",now," first_legal=",first_legal," legal_launches=",safe_shots," blind_launches=",blind_shots," main_hp=",scene._turret_health.main)
		if first_legal<0 or blind_shots!=0 or safe_shots==0: failures+=1
		scene.queue_free(); await process_frame
	print("LIVE_BLIND_PRESETS failures=",failures); quit(failures)
