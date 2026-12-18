extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func ck(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func key(code: Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	for down in [true,false]:
		ev.pressed=down
		root.push_input(ev,true)
func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	key(KEY_F2)
	await scene_changed
	var lab=current_scene
	for id in ["anti_armor","lance"]:
		var button = lab.find_child("Inspect_"+id,true,false)
		if not button: quit(1);return
		button.pressed.emit()
		await process_frame
		if not is_instance_valid(lab.exhibit): quit(1);return
		var mesh_count:int=lab.exhibit.find_children("*","MeshInstance3D",true,false).size()
		ck(mesh_count==(60 if id=="anti_armor" else 55) and not is_instance_valid(lab.arena) and lab.strip.text.contains("不改变航程装配"),id+" actual geometry in noncombat stand")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			ck(root.get_texture().get_image().save_png("res://evidence/combat-art-"+id+".png")==OK,"capture "+id)
		key(KEY_ESCAPE)
		await process_frame
		ck(not is_instance_valid(lab.exhibit) and lab.menu.visible,"return to menu")
	print("ARMORY_INSPECTION failures=",failures)
	quit(failures)
