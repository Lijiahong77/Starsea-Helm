extends SceneTree

func target(_origin: Vector3, _key: String) -> Dictionary:
	return {"key": "main", "position": Vector3(0, 3, 7)}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var factory = load("res://features/gameplay/factory.gd").new()
	var parent := Node3D.new()
	root.add_child(parent)
	parent.add_child(factory)
	factory.target_provider = target
	var hit = factory.spawn_enemy("bomber", Vector3(0, 20, 140), parent)
	var control = factory.spawn_enemy("bomber", Vector3(0, 20, 140), parent)
	hit.set_physics_process(false)
	control.set_physics_process(false)
	hit.take_trial_damage(1.0)
	for i in range(30):
		hit._physics_process(1.0 / 60.0)
		control._physics_process(1.0 / 60.0)
	var reacted: bool = hit.global_position.distance_to(control.global_position) > 0.1
	print("PASS bomber damage alters movement" if reacted else "FAIL bomber damage alters movement")
	parent.queue_free()
	await process_frame
	quit(0 if reacted else 1)
