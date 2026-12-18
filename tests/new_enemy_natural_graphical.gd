extends SceneTree
## Opt-in graphical run of the actual whitebox, with new enemies and normal flight.
## Existing enemies and auto turrets are paused to isolate enemy damage. Target HP raised.
const FACTORY = preload("res://features/enemies/enemy_factory.gd")
var trial: Node3D
var shots := {"interceptor": 0, "bomber": 0, "armored": 0}
var hits := 0
var first_image := false

func gate() -> bool:
	return is_instance_valid(trial) and trial._battle_state == "active"

func on_hit(key: String, amount: float) -> void:
	hits += 1
	trial._apply_enemy_damage(key, amount)

func on_shot(_shot: Node3D, enemy: Node3D) -> void:
	var kind: String = enemy.get_meta("enemy_kind")
	shots[kind] += 1
	if not first_image:
		first_image = true
		capture.call_deferred()

func capture() -> void:
	await RenderingServer.frame_post_draw
	var path := "D:/hermes/profiles/gamedev-master/cache/scratch/new_enemy_natural.png"
	root.get_texture().get_image().save_png(path)
	print("SCREENSHOT ", path)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := load("res://scenes/whitebox_view.tscn") as PackedScene
	if scene == null:
		print("FAIL scene missing")
		quit(1)
		return
	trial = scene.instantiate()
	root.add_child(trial)
	await process_frame
	for old in trial.get_node("Interceptors").get_children():
		old.set_physics_process(false)
	trial.get_node("TrialAutoTurrets").set_physics_process(false)
	trial._start_trial_battle()
	for key in trial._turret_health:
		trial._turret_health[key] = 10000.0
	var factory := FACTORY.new()
	factory.target_provider = trial._find_trial_target
	factory.battle_enabled = gate
	factory.turret_hit.connect(on_hit)
	factory.projectile_spawned.connect(on_shot)
	trial.add_child(factory)
	var enemies: Array = []
	for setup in [["interceptor", Vector3(0, 5, -78)], ["bomber", Vector3(-78, 5, 0)], ["armored", Vector3(0, 38, -170)]]:
		var enemy: Node3D = factory.spawn_enemy(setup[0], setup[1], trial)
		if not is_instance_valid(enemy):
			print("FAIL spawn ", setup[0])
			quit(1)
			return
		enemies.append([enemy, enemy.global_position])
	# Accelerated simulation, not an ordinary full encounter or subjective playtest.
	Engine.time_scale = 3.0
	for frame in range(1000):
		await physics_frame
	Engine.time_scale = 1.0
	var failed := false
	for item in enemies:
		var enemy: Node3D = item[0]
		var kind: String = enemy.get_meta("enemy_kind")
		var moved: float = enemy.global_position.distance_to(item[1])
		print("NATURAL ", kind, " moved=", moved, " shots=", shots[kind])
		if moved < 1.0 or shots[kind] == 0:
			failed = true
	print("NATURAL hits=", hits, " health=", trial._turret_health)
	if hits == 0:
		failed = true
	trial.queue_free()
	quit(1 if failed else 0)
