extends RefCounted
## Presentation only. A missing health record or an uninstalled adapter is not a loss.
const BOW := preload("res://art_v01/wrecks/wreck_bow_main.glb")
const SECONDARY := preload("res://art_v01/wrecks/wreck_secondary.glb")
var bow_art: Node3D
var bow_layers := {}
var losses := {}

func bind_bow(base: Node3D) -> void:
	bow_art = base.get_node_or_null("BowArt")
	if not bow_art: return
	# Install has already moved each turning/pitching piece outside BowArt.
	# Legacy draw instances have zero layers and must never be resurrected.
	for mesh: MeshInstance3D in base.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers: bow_layers[mesh] = mesh.layers

func sync(health: Dictionary, slots: Dictionary) -> void:
	update_mount("main", bow_art, health)
	for key: String in slots:
		update_mount(key, slots[key].adapter.model, health)

func update_mount(key: String, model: Node3D, health: Dictionary) -> void:
	var lost := is_instance_valid(model) and health.has(key) and float(health[key]) <= 0.0
	if losses.has(key):
		var previous: Dictionary = losses[key]
		if lost and is_instance_valid(previous.model) and previous.model == model: return
		previous.wreck.free()
		if key == "main":
			for mesh in bow_layers: mesh.layers = bow_layers[mesh]
		elif is_instance_valid(previous.model):
			previous.model.visible = previous.was_visible
		losses.erase(key)
	if not lost: return
	var wreck := (BOW if key == "main" else SECONDARY).instantiate() as Node3D
	wreck.name = "DestroyedArt"
	model.get_parent().add_child(wreck)
	wreck.transform = model.transform # Static mount shoe, not a moving yaw/pitch joint.
	losses[key] = {"wreck": wreck, "model": model, "was_visible": model.visible}
	if key == "main":
		for mesh in bow_layers: mesh.layers = 0
	else:
		model.hide()
