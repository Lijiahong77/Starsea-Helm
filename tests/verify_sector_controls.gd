extends SceneTree
## 验证方向键选区、Q/E 选炮与后视语义；不宣称覆盖玩家操作手感。
func _initialize() -> void:
	_run.call_deferred()

func _key(scene: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	scene._input(event)

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.has_method("_select_sector") or not scene.has_method("_cycle_turret"):
		print("FAIL: sector selection and dedicated Q/E cycle missing")
		scene.queue_free()
		quit(1)
		return
	var failures := 0
	var second_base: Node3D = scene.get_node("Ship").find_child("Port_Base_001", true, false)
	if second_base == null or second_base.visible:
		print("FAIL empty second slot has visible cannon")
		failures += 1
	scene._on_refit_changed("port", 1, "重炮")
	if second_base == null or not second_base.visible:
		print("FAIL installed second slot has hidden cannon")
		failures += 1
	scene.loadout["port"][1] = "重炮"
	_key(scene, KEY_2)
	var initial: bool = scene._view_index == 1
	_key(scene, KEY_E)
	var next: bool = scene._view_index == 4
	_key(scene, KEY_Q)
	var previous: bool = scene._view_index == 1
	print("PORT_DEFAULT=", initial, " E_NEXT=", next, " Q_PREV=", previous)
	if not initial or not next or not previous:
		failures += 1
	_key(scene, KEY_2)
	_key(scene, KEY_2)
	if scene._view_index != 1:
		print("FAIL repeated direction key changed turret")
		failures += 1
	_key(scene, KEY_5)
	var rear: bool = scene._view_index == 7 and (-scene.camera.global_basis.z).dot(Vector3.BACK) > 0.99
	_key(scene, KEY_E)
	if not rear or scene._view_index != 7:
		print("FAIL rear is not rear or Q/E changed rear")
		failures += 1
	print("SECTOR_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
