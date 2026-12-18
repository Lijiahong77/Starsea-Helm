extends SceneTree
var bad := 0
func check(ok: bool, title: String):
	if not ok: bad += 1
	print("PASS " if ok else "FAIL ",title)
func _initialize(): run.call_deferred()
func run():
	var game = load("res://features/test_bench/arena.tscn").instantiate()
	root.add_child(game)
	if not game.begin({"wave":-1}): quit(1); return
	var enemy = game.sample
	var guns = game.get_node("TrialAutoTurrets")
	# Inspect at a single simulation instant: a fast departing contact has its
	# present center inside the traverse stop but its predicted intercept outside.
	enemy.set_physics_process(true)
	for key: String in ["port_0","port_1"]:
		var adapter = game.loadout_bridge.slots[key].adapter
		var center: Vector3 = game.VIEWS[game.SECTOR_VIEWS.port[int(key.right(1))]][2]
		center.y = 0
		var edge := center.normalized().rotated(Vector3.UP,deg_to_rad(game.sub_yaw_limit_degrees - 2.0))
		var o: Vector3 = adapter.muzzle_pose(0).position
		enemy.global_position=o+edge*90
		enemy._heading=edge.rotated(Vector3.UP, PI/2); enemy.speed=32
		var predicted: Vector3=guns._lead(o,enemy,game.loadout_bridge.config(key).projectile_speed)
		check(not guns._aim_angles(key,enemy.global_position-o).is_empty() and guns._aim_angles(key,predicted-o).is_empty(),key+" former predicted-only rejection")
		check(guns._select_target(key)==enemy and guns._fire_at(key,enemy), key+" launches from actual barrel at legal edge")
		enemy.global_position=o+center.normalized()*210
		check(guns._select_target(key)==null,key+" out-of-range target rejected")
		enemy.global_position=o-center.normalized()*65
		check(guns._select_target(key)==null,key+" opposite arc rejected")
	for key in game._turret_health: game._turret_health[key]=0
	game._turret_health.dorsal_0=25; enemy.global_position=game._turret_position("dorsal_0")+Vector3(0,10,60)
	check(guns.can_counter_from(enemy,enemy.global_position),"only surviving dorsal covers rear")
	game._turret_health.dorsal_0=0; game._turret_health.dorsal_1=25
	check(not guns.can_counter_from(enemy,enemy.global_position) and guns.counter_waypoints(enemy).is_empty(),"empty mount cannot provide counterfire or waypoint")
	game.queue_free(); await process_frame
	print("PORT_EDGE failures=",bad); quit(bad)
