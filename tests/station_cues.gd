extends SceneTree
## Standalone cue contract (Dummy audio, real-time mixing; do not use --fixed-fps).
const CUES := "res://features/voyage/station_cues.gd"
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not ResourceLoader.exists(CUES):
		push_error("Missing station cue module")
		quit(1)
		return
	var cues: Node3D = load(CUES).new()
	root.add_child(cues)
	cues.call("set_phase", "approach", 1)
	var berth := cues.get_node_or_null("Berth") as Node3D
	check(berth != null and berth.is_visible_in_tree(), "Silent approach must reveal a physical berth")
	cues.call("set_phase", "battle", 1)
	check(berth != null and not berth.is_visible_in_tree(), "No combat landmark")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0, capture)
	var bell := cues.get_node_or_null("DockLatch") as AudioStreamPlayer
	if bell == null:
		push_error("Missing audible dock latch")
		cues.free()
		quit(1)
		return
	cues.call("set_phase", "cruise", 0)
	await create_timer(0.4).timeout
	var cabin_peak := await _peak(capture, 0.16)
	check(cabin_peak > 0.001, "Cruise cabin PCM must reach the mixer")
	cues.call("set_phase", "approach", 1)
	check(not bell.playing, "Approach is not yet a dock confirmation")
	cues.call("set_phase", "docked", 1)
	check(bell.playing and berth.get_node("LockedGangway").visible, "Lock has sound and a persistent visual equivalent")
	var latch_peak := await _peak(capture, 0.20)
	check(latch_peak > 2.0 * cabin_peak, "Dock confirmation rises above cabin")
	cues.call("set_phase", "docked", 1)
	check(bell.get_playback_position() > 0.07, "Repeated status must not restart latch")
	await create_timer(0.9).timeout
	cues.call("set_phase", "approach", 1)
	cues.call("set_phase", "docked", 1)
	check(not bell.playing, "One lock cue per visit, including duplicate transitions")
	var settled := await _peak(capture, 0.15)
	check(settled > 0.0001 and settled < latch_peak * 0.35, "Only quiet berth ambience remains")
	cues.call("set_phase", "approach", 2)
	cues.call("set_phase", "docked", 2)
	check(bell.playing, "A different stop gets a fresh cue")
	for exit_phase in ["battle", "defeat"]:
		cues.call("set_phase", exit_phase, 2)
		await create_timer(0.26).timeout
		var exit_peak := await _peak(capture, 0.15)
		check(exit_peak < 0.00001 and not berth.visible and not bell.playing, "No visual/audio residue on " + exit_phase)
		print("STATION_MIX ", exit_phase, " peak=", exit_peak)
		cues.call("set_phase", "docked", 3)
	print("STATION_MIX cruise=", cabin_peak, " latch=", latch_peak, " docked=", settled)
	cues.free()
	await create_timer(0.2).timeout
	check(await _peak(capture, 0.12) < 0.00001, "Removing the module silences its audio")
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	print("STATION_CUES failures=", failures)
	quit(failures)

func _peak(capture: AudioEffectCapture, duration: float) -> float:
	capture.clear_buffer()
	await create_timer(duration).timeout
	var frames := capture.get_frames_available()
	check(frames > 0, "Dummy mixer supplied no frames")
	var peak := 0.0
	for sample in capture.get_buffer(frames):
		peak = maxf(peak, absf(sample.x))
	return peak
