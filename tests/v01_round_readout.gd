extends SceneTree
## Controlled enemy pose, synchronous physical steps, normal HUD and current player camera.
var errors := 0
var hostile: Node3D
var game
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ", label)
	if not ok: errors += 1
func capture(label: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://evidence/round-"+label+".png") == OK, "render "+label)
func run():
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK: quit(1);return
	await scene_changed
	game = current_scene
	if not game.has_method("_spawn_wave_member"): quit(1);return
	game._start_trial_battle()
	if not game._wave_active(): quit(1);return
	game._remove_enemies()
	var auto = game.get_node("TrialAutoTurrets")
	auto.set_physics_process(false)
	var muzzle: Node3D = game.main_muzzle
	var pos: Vector3 = muzzle.global_position + muzzle.global_basis.y.normalized() * 56 + Vector3(25,7,0)
	if not game._spawn_wave_member("bomber", pos, 1.0, "", "auto"): quit(1);return
	var enemy = game.get_node("Interceptors").get_children().back()
	enemy.set_physics_process(false)
	enemy._target_key = "main"
	var target: Dictionary = game._find_trial_target(pos, "main")
	var port: Node3D = enemy.find_child("Bomber_Muzzle",true,false)
	for i in 3:
		var axis: Vector3 = (target.position - port.global_position).normalized()
		enemy.visual.look_at(enemy.visual.global_position + axis,Vector3.UP,true)
	game.enemy_factory.projectile_spawned.connect(func(p,_e):hostile=p)
	enemy.attack_requested.emit(enemy)
	check(hostile != null and hostile.get_script().resource_path == "res://features/enemies/projectile.gd" and hostile.has_node("IncomingDiamond"),"live factory emits marked incoming round")
	check(auto._fire_at("main",enemy),"standard automatic main fired")
	if errors:quit(1);return
	var friendly = game.get_node("TrialProjectiles").get_children().back()
	friendly.set_physics_process(false); hostile.set_physics_process(false)
	check(friendly.has_node("OutgoingTracer") and friendly.auto_source == "main","actual friendly automatic tracer")
	var expected_damage: float = friendly.damage
	var hp: float = enemy.hp
	var mount_hp: float = game._turret_health.main
	# Give the real monitor feeds a chance to draw before sampling the stage.
	for i in 45: await process_frame
	game._hit_notice.text = ""; game._notice_time = 0
	friendly._physics_process(0.15); hostile._physics_process(0.15)
	print("SCREEN normalized friendly=",game.camera.unproject_position(friendly.global_position)/root.get_visible_rect().size," incoming=",game.camera.unproject_position(hostile.global_position)/root.get_visible_rect().size," viewport=",root.get_visible_rect())
	await capture("crossfire")
	for i in 120:
		if friendly.is_queued_for_deletion(): break
		friendly._physics_process(1.0/60.0)
	var spark = game.get_node_or_null("RoundContact")
	check(enemy.hp == hp - friendly.damage and spark != null and spark.global_position.is_equal_approx(friendly.global_position),"real automatic impact at actual contact, exact damage")
	check(game._hit_notice.text == "", "ordinary auto hit does not set central notice")
	print("CONTACT projected=",game.camera.unproject_position(friendly.global_position)/root.get_visible_rect().size," contact=",friendly.global_position," center=",enemy.global_position)
	await capture("contact")
	for i in 240:
		if hostile.is_queued_for_deletion():break
		hostile._physics_process(1.0/60.0)
	check(hostile.is_queued_for_deletion() and game._turret_health.main == mount_hp-hostile.damage,"real incoming impact applies exact damage")
	var hostile_spark := false
	for child in game.get_children():
		if child is MeshInstance3D and child != spark and child.global_position.is_equal_approx(hostile.global_position): hostile_spark = true
	check(hostile_spark,"incoming impact at real mount contact")
	var missed = game._fire_main_gun()
	missed.global_position += Vector3.UP * 300
	var count: int = game.get_child_count()
	missed._physics_process(missed.lifetime)
	check(missed.is_queued_for_deletion() and game.get_child_count()==count and enemy.hp == hp-expected_damage,"miss creates neither flash nor damage")
	game._spawn_wave_member("armored", pos + Vector3.UP * 25, 1.0, "", "auto")
	var armored = game.get_node("Interceptors").get_children().back()
	armored.take_trial_damage(1,"main")
	check(game._hit_notice.text == "", "automatic shield chip stays local")
	armored.take_trial_damage(armored.shield_hp,"main")
	check("击破" in game._hit_notice.text,"shield break still prominent")
	game._apply_jam("main")
	check("干扰" in game._hit_notice.text,"jam alert retained")
	game._apply_enemy_damage("port_0", game._turret_health.port_0)
	check("失守" in game._hit_notice.text,"mount loss alert retained")
	print("ROUND_READOUT errors=",errors)
	quit(errors)
