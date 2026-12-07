extends Node3D
## An inspection stand, not a combat mount. Do not create a progression adapter,
## flight, gun or projectile; examining art must never grant an unlock.
const MODELS := {
	"anti_armor": preload("res://art_v01/combat/turret_07_anti_armor.glb"),
	"lance": preload("res://art_v01/combat/turret_09_lance.glb"),
}
var eye: Camera3D
var azimuth := 0.9

func setup(id: String) -> bool:
	if not MODELS.has(id): return false
	var body: Node3D = MODELS[id].instantiate()
	add_child(body)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("19242f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dceaf5")
	env.ambient_light_energy = 0.65
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	for angle: Vector3 in [Vector3(-48,-28,0), Vector3(-18,150,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.0 if angle.y < 0.0 else 0.55
		add_child(light)
	eye = Camera3D.new()
	eye.fov = 40.0
	add_child(eye)
	eye.make_current()
	frame_model()
	return true

func _process(delta: float) -> void:
	if not eye: return
	azimuth += delta * (float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))) * 1.2
	frame_model()

func frame_model() -> void:
	var center := Vector3(0, 0.8, -0.6)
	eye.position = center + Vector3(sin(azimuth) * 6.2, 2.5, -cos(azimuth) * 6.2)
	eye.look_at(center, Vector3.UP)
