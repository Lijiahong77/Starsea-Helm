extends Node
## Original short instrument-panel tones. Bearings identify the affected socket, not the enemy.
const RATE := 16000
const PREFS := "user://bridge_audio.cfg"
var prefs_path := PREFS
var level := 80
var muted := false
var shot := AudioStreamPlayer.new()
var alarm := AudioStreamPlayer.new()
var _clips := {}
var _loss := false
var _next_shot := 0
var caption := Label.new()

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(prefs_path) == OK:
		level = clampi(int(cfg.get_value("mix", "percent", level)), 10, 100)
		muted = bool(cfg.get_value("mix", "mute", false))
	shot.volume_db = -20.0
	alarm.volume_db = -10.0
	add_child(shot)
	add_child(alarm)
	for event in ["shot", "beam", "jam", "loss"]:
		for side in ([-1, 0, 1] if event in ["jam", "loss"] else [0]):
			_clips[event + str(side)] = _tone(event, side)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	caption.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_left = -300
	caption.offset_top = -36
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.offset_right = -16
	caption.offset_bottom = -10
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_constant_override("outline_size", 4)
	_apply_mix()

func handle_key(e: InputEvent) -> bool:
	if not e is InputEventKey or not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed: return false
	match e.keycode:
		KEY_M: muted = not muted
		KEY_MINUS, KEY_KP_SUBTRACT: level = maxi(10, level - 10); muted = false
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: level = mini(100, level + 10); muted = false
		_: return false
	_apply_mix()
	var cfg := ConfigFile.new()
	cfg.set_value("mix", "percent", level)
	cfg.set_value("mix", "mute", muted)
	if cfg.save(prefs_path) != OK: push_warning("Cannot save bridge audio preferences")
	return true

func _apply_mix() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(level / 100.0))
	AudioServer.set_bus_mute(0, muted)
	caption.text = ("已静音　M 恢复" if muted else "音量 %d%%　M 静音" % level) + "　− / + 调节"

func clear() -> void:
	shot.stop()
	alarm.stop()
	_loss = false
	_next_shot = 0

func fired(beam: bool) -> void:
	# Salvos, spread pellets and automatic turrets share one quiet voice; don't queue stale sounds.
	var now := Time.get_ticks_msec()
	if muted or alarm.playing or now < _next_shot: return
	_next_shot = now + 110
	shot.stream = _clips[("beam" if beam else "shot") + "0"]
	shot.play()

func warn_mount(key: String, lost: bool) -> void:
	if muted or (alarm.playing and _loss and not lost): return
	var side := -1 if key.begins_with("port_") else (1 if key.begins_with("starboard_") else 0)
	shot.stop()
	_loss = lost
	alarm.stream = _clips[("loss" if lost else "jam") + str(side)]
	alarm.play()

func _tone(event: String, side: int) -> AudioStreamWAV:
	var duration: float = {"shot":0.085, "beam":0.12, "jam":0.29, "loss":0.46}[event]
	var count := ceili(duration * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 4)
	for i in count:
		var t := float(i) / RATE
		var signal_value: float
		match event:
			"jam": # Two separated rising chirps.
				var p := fmod(t, 0.155)
				signal_value = sin(TAU * (530.0*p + 820.0*p*p)) * smoothstep(0, 0.008, p) * (1.0-smoothstep(0.062, 0.10, p))
			"loss": signal_value = sin(TAU*(345.0*t - 166.0*t*t)) * exp(-3.2*t)
			"beam": signal_value = sin(TAU*(190.0*t + 1000.0*t*t)) * exp(-14.0*t)
			_: signal_value = (sin(TAU*115*t) + 0.35*sin(TAU*315*t)) * exp(-42*t)
		var sample := 19000.0 * signal_value * smoothstep(0, 0.005, t) * (1.0-smoothstep(duration-0.012, duration, t))
		bytes.encode_s16(i*4, roundi(sample * (0.35 if side > 0 else 1.0)))
		bytes.encode_s16(i*4+2, roundi(sample * (0.35 if side < 0 else 1.0)))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.data = bytes
	return wav
