extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game = current_scene
	if not game.has_method("set_tactical_trial_override"): quit(1); return
	game.set_tactical_trial_override("support_screen")
	game._start_trial_battle()
	game._process(0.5)
	check(game._battle_status.text.contains("左舷　母机") and game._battle_status.text.contains("右舷　干扰机"), "mixed contacts use current ship-relative sides")
	var jammer = game.get_node("Interceptors").get_child(1)
	jammer.global_position = game.get_node("Ship").to_global(Vector3(0, 85, 7))
	game._process(0.5)
	check(game._battle_status.text.contains("上方　干扰机") and not game._battle_status.text.contains("右舷　干扰机"), "contact moved; old bearing removed")
	game.enemy_factory.jammer_hit.emit("port_0")
	jammer.take_trial_damage(1.0)
	check(game._hit_notice.text.contains("左舷 1 号受干扰"), "ordinary hit cannot mask jammed socket")
	game.enemy_factory.turret_hit.emit("dorsal_0", 999.0)
	jammer.take_trial_damage(9999.0)
	game._process(0.5)
	check(game._hit_notice.text.contains("顶部 1 号 已失守") and game._battle_status.text.contains("受干扰：左舷 1 号"), "loss survives kill; jam remains separately visible")
	check(not game._battle_status.text.contains("上方　干扰机"), "destroyed contact removed")
	game._process(6.0)
	var carrier = game.get_node("Interceptors").get_child(0)
	carrier.take_trial_damage(1.0)
	check(not game._battle_status.text.contains("受干扰：") and game._hit_notice.text.contains("命中"), "recovery clears jam row; routine feedback resumes")
	carrier.take_trial_damage(9999.0)
	check(game.voyage_phase == "cruise" and not game._battle_status.text.contains("当前接触"), "transit clears combat contacts")
	print("CONTACT_WATCH failures=", failures)
	quit(failures)
