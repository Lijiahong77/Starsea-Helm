extends Node3D
## A single port-bow repair gantry in the shared world. No gameplay, camera or HUD ownership.
@export var berth_position := Vector3(-82, 15, -130)
@export_range(0.2, 6.0, 0.1) var approach_seconds := 1.5
@export_range(-60.0, 0.0, 0.5) var cabin_db := -26.0
@export_range(-60.0, 0.0, 0.5) var dock_latch_db := -12.0

const SAMPLE_RATE := 12000
static var _fan_pcm: AudioStreamWAV
static var _latch_pcm: AudioStreamWAV

var _phase := ""
var _stop := -1
var _berth: Node3D
var _bridge: MeshInstance3D
var _motion: Tween
var _mix: Tween
var _fan: AudioStreamPlayer
var _latch: AudioStreamPlayer
var _sounded_stop: Variant = null

func _ready() -> void:
	if not _berth:
		_build_berth()
		_build_audio()
	_apply_phase()

func _exit_tree() -> void:
	if _motion:
		_motion.kill()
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
	if _motion:
		_motion.kill()
	_berth.visible = _phase in ["approach", "docked"]
	_bridge.visible = _phase == "docked"
	if _phase == "approach":
		_berth.position = berth_position * 1.85
		_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_motion.tween_property(_berth, "position", berth_position, approach_seconds)
	else:
		_berth.position = berth_position

func _build_berth() -> void:
	_berth = Node3D.new()
	_berth.name = "Berth"
	add_child(_berth)
	_berth.rotation_degrees.y = -19
	var hull := _paint(Color("677e8c"))
	var rib := _paint(Color("344b5a"))
	var cabin := _paint(Color("91a5a9"))
	var strip := _paint(Color("cebc8b"), true)
	# One asymmetric dry-dock frame, not a fleet of small blinking contacts.
	_box(Vector3(0,-3,0), Vector3(25,2.4,4), hull)
	_box(Vector3(-8,0,0), Vector3(3.4,16,4.5), hull)
	_box(Vector3(-5,7,0), Vector3(9,2,5), cabin)
	_box(Vector3(-4,7,2.6), Vector3(6.5,0.65,0.3), strip)
	_box(Vector3(9,0,0), Vector3(2,7.5,3.2), hull)
	_box(Vector3(7,3.7,0), Vector3(6,1.4,3.8), cabin)
	_box(Vector3(4,-5.7,0), Vector3(11,3.7,5.6), rib)
	for x in [0,4,8]:
		_box(Vector3(x,-5.6,3), Vector3(2.7,2.2,0.6), hull)
	var brace := _box(Vector3(-4,0,0), Vector3(1.2,8.4,2), rib)
	brace.rotation_degrees.z = -37
	# A continuous gangway spans the opening on lock: shape changes even in grayscale / mute.
	_bridge = _box(Vector3(0,2,0), Vector3(17,1.0,2.5), strip)
	_bridge.name = "LockedGangway"

func _paint(color: Color, unshaded := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _box(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	block.material = mat
	var piece := MeshInstance3D.new()
	piece.mesh = block
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_berth.add_child(piece)
	return piece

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
