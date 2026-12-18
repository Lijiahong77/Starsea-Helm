extends SceneTree
## 受控伤害清空首波，验证回到准备、保留配置、开战复位耐久及重生敌机。
func _initialize() -> void:
	_run.call_deferred()
func press(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e
func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.trial_auto_enabled = false
	scene._input(press(KEY_SPACE))
	scene._apply_enemy_damage("port_0", 12.0)
	var hurt_hp: float = scene._turret_health["port_0"]
	for enemy in scene.get_node("Interceptors").get_children():
		enemy.take_trial_damage(1000.0)
	await process_frame
	await process_frame
	var prepares: bool = scene._battle_state == "preparing"
	var hp_report: bool = scene._turret_health["port_0"] == hurt_hp
	scene._input(press(KEY_B))
	var can_refit: bool = scene._refit.visible
	if can_refit:
		scene._refit._select_slot("port", 1)
		scene._refit._install("速射炮")
		scene._refit.close_refit()
	scene._input(press(KEY_SPACE))
	await process_frame
	var enemies := scene.get_node("Interceptors").get_children()
	var spawned: bool = enemies.size() == 3
	var reset_hp: bool = scene._turret_health["port_0"] == scene.trial_sub_hp
	var loadout_kept: bool = scene.loadout["port"][1] == "速射炮" and scene._turret_health.has("port_1")
	var fresh_enemy := true
	for enemy in enemies:
		fresh_enemy = fresh_enemy and enemy.hp == enemy.max_hp
	var active: bool = scene._battle_state == "active"
	var ok := prepares and hp_report and can_refit and spawned and reset_hp and loadout_kept and fresh_enemy and active
	print("CLEAR_PREP=",prepares," DAMAGE_REPORT=",hp_report," REFIT=",can_refit," NEW_THREE=",spawned," FRESH_ENEMIES=",fresh_enemy," RESET_HP=",reset_hp," LOADOUT=",loadout_kept," ACTIVE=",active)
	print("WAVE_LOOP_FAILURES=",0 if ok else 1)
	scene.queue_free()
	quit(0 if ok else 1)
