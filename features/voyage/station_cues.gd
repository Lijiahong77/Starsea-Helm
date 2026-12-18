extends Node3D
## The port stays fixed. Translate the ship plus eye during peaceful approach;
## each SubViewport has its own transform space, so offset its camera too.
const AIR_ENTRY := Vector3(7, 25, 137)
@export_range(0.2, 8.0, 0.1) var approach_seconds := 5.4
@export_range(-60.0, 0.0, 0.5) var cabin_db := -26.0
@export_range(-60.0, 0.0, 0.5) var dock_latch_db := -12.0

const SAMPLE_RATE := 12000
static var _fan_pcm: AudioStreamWAV
static var _latch_pcm: AudioStreamWAV

var _phase := ""
var _stop := -1
var _berth: Node3D

var _mix: Tween
var _fan: AudioStreamPlayer
var _latch: AudioStreamPlayer
var _sounded_stop: Variant = null
var _port: Node3D
var _planet: MeshInstance3D
var _rig: Node3D
var _rig_origin := Vector3.ZERO
var _feed_origins := {}
var _world_env: WorldEnvironment
var _space: Environment
var _day: Environment
var service_required := false
var weather := preload("res://features/voyage/orbital_weather.gd").new()

func _ready() -> void:
	if not _berth:
		_build_berth()
		_build_audio()
		var parent := get_parent()
		if parent is Node3D and parent.has_node("Ship") and parent.has_node("LiveFeeds"):
			_rig = parent; _rig_origin = _rig.position
			for feed in parent.get_node("LiveFeeds").get_children():
				var eye := feed.get_node_or_null("Camera3D") as Camera3D
				if eye: _feed_origins[eye] = eye.position
			_world_env = parent.get_node("WorldEnvironment"); _space = _world_env.environment
			_day = _space.duplicate(); _day.background_mode = Environment.BG_SKY
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color("517e91"); sky_mat.sky_horizon_color = Color("e5c6a0")
			sky_mat.ground_horizon_color = Color("dcb99c"); sky_mat.ground_bottom_color=Color("817267")
			var sky := Sky.new(); sky.sky_material = sky_mat; _day.sky = sky
	_apply_phase()

func _exit_tree() -> void:
	_offset_ship(Vector3.ZERO)
	if is_instance_valid(_world_env): _world_env.environment = _space
	if _mix:
		_mix.kill()
	_phase = ""
	_sounded_stop = null
	request_ready()

## Safe to call before add_child or every frame. stop_index belongs to the voyage controller.
func set_phase(phase: String, stop_index: int) -> void:
	if phase == _phase and stop_index == _stop:
		return
	_phase = phase
	_stop = stop_index
	if is_node_ready():
		_apply_phase()

func _apply_phase() -> void:
	_update_sound()
	_berth.visible = _phase in ["approach", "docked"]
	_planet.visible = _phase == "cruise" and _stop > 0
	weather.cover(0.0,0.0)
	if _planet.visible: weather.identify(_stop)
	if _planet.visible or _berth.visible: _port.prepare()
	if is_instance_valid(_world_env): _world_env.environment = _day if _berth.visible else _space
	if _berth.visible:
		_port.set_berth_service(_phase == "docked", service_required)
		_port.identify(maxi(1,_stop))
		if _day: weather.color_sky(_day.sky.sky_material,maxi(1,_stop))
	if _phase == "approach":
		_offset_ship(AIR_ENTRY)
		weather.cover(1.0,1.0)
	else:
		_offset_ship(Vector3.ZERO)


## The same clock that changes phase drives both sides of the concealed cut.
## No drifting tween or rendered frame with clear air between the two worlds.
func transit_sample(t: float) -> void:
	if _phase == "cruise" and _stop>0:
		_offset_ship(weather.CENTER.normalized()*424.0*smoothstep(0.0,1.0,t))
		weather.cover(smoothstep(0.60,0.93,t),t)
	elif _phase == "approach":
		weather.cover(1.0-smoothstep(0.03,0.36,t),1.0+t)
		_descend(sin(t*PI*0.5))

func _descend(t: float) -> void:
	_offset_ship(Vector3(AIR_ENTRY.x*(1.0-t), AIR_ENTRY.y*pow(1.0-t,1.35), AIR_ENTRY.z*(1.0-t)))

func _offset_ship(offset: Vector3) -> void:
	if not is_instance_valid(_rig): return
	_rig.position = _rig_origin + offset
	for eye in _feed_origins:
		if is_instance_valid(eye): eye.position = _feed_origins[eye] + offset

func _build_berth() -> void:
	_berth = Node3D.new()
	_berth.name = "Berth"
	add_child(_berth)
	_berth.top_level = true
	_port = preload("res://features/voyage/surface_port.gd").new(); _berth.add_child(_port)

	_planet = MeshInstance3D.new(); _planet.name="DestinationLimb"
	var sphere:=SphereMesh.new();sphere.radius=175;sphere.height=350
	_planet.mesh=sphere;add_child(_planet);weather.setup(self,_planet)

func _build_audio() -> void:
	if not _fan_pcm:
		_fan_pcm = _synthesize(true)
		_latch_pcm = _synthesize(false)
	_fan = AudioStreamPlayer.new()
	_fan.name = "CabinFan"
	_fan.stream = _fan_pcm
	add_child(_fan)
	_latch = AudioStreamPlayer.new()
	_latch.name = "DockLatch"
	_latch.stream = _latch_pcm
	add_child(_latch)

func _update_sound() -> void:
	if _mix:
		_mix.kill()
	if _phase == "defeat":
		_sounded_stop = null # Restart may revisit the identical stop index.
	if _phase not in ["cruise", "approach", "docked"]:
		_latch.stop()
		if _fan.playing:
			_mix = create_tween()
			_mix.tween_property(_fan, "volume_linear", 0.0, 0.12)
			_mix.tween_callback(_fan.stop)
		return
	if _phase == "docked" and _sounded_stop != _stop:
		_sounded_stop = _stop
		_latch.volume_db = dock_latch_db
		_latch.play()
	elif _phase != "docked":
		_latch.stop()
	if not _fan.playing:
		_fan.volume_linear = 0.0
		_fan.play()
	var locked := _phase == "docked"
	_mix = create_tween().set_parallel(true)
	_mix.tween_property(_fan, "volume_linear", db_to_linear(cabin_db - (5.0 if locked else 0.0)), 0.28)
	_mix.tween_property(_fan, "pitch_scale", 0.82 if locked else 1.0, 0.28)

## Original mono PCM. Whole-Hz harmonics make the one-second fan loop seamless.
## The lock is a damped metal strike and a delayed soft mechanical catch, not an alarm.
func _synthesize(loop: bool) -> AudioStreamWAV:
	var count := SAMPLE_RATE if loop else int(SAMPLE_RATE * 0.72)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var a := TAU * t
		var wave: float
		if loop:
			wave = 0.28 * sin(73 * a) + 0.11 * sin(146 * a) + 0.06 * sin(219 * a + 0.6 * sin(a))
		else:
			wave = (0.49 * sin(132 * a) + 0.24 * sin(268 * a) + 0.12 * sin(617 * a)) * exp(-11.0 * t) * smoothstep(0.0, 0.009, t)
			var catch_t := maxf(0.0, t - 0.105)
			wave += 0.23 * sin(TAU * 336 * catch_t) * exp(-15.0 * catch_t) * smoothstep(0.0, 0.007, catch_t)
			wave *= 1.0 - smoothstep(0.64, 0.72, t)
		pcm.encode_s16(i * 2, roundi(32767.0 * wave))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = pcm
	if loop:
		wav.loop_end = count
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav
