extends SceneTree
## Smoke the actual surface controller outside the expensive voyage. The full flight
## and ship-mounted camera are separately covered by planet_approach.gd.
var failures:=0
func _initialize():run.call_deferred()
func ck(ok:bool,why:String):
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",why)
func run():
	var cues=load("res://features/voyage/station_cues.gd").new();root.add_child(cues)
	ck(cues._port.layout==null,"no full station instantiated for opening briefing")
	cues.set_phase("cruise",1);var port=cues._port
	var id:int=port.layout.get_instance_id();ck(not port.layout.is_visible_in_tree(),"cruise warms the station out of view")
	cues.set_phase("approach",1)
	ck(port.layout.scene_file_path=="res://service_port_c_v01/station_layout.tscn" and port.layout.get_child_count()==75,"actual C layout")
	ck(port.layout.find_children("approach_lamp*","Node3D",false,false).size()==32 and port.layout.find_children("building_*","Node3D",false,false).size()==25,"32 runway lamps / 25 buildings")
	ck(port.approach_dock.is_visible_in_tree() and port.approach_dock.global_transform==port.layout.global_transform,"approach workcell coincident with fixed world frame")
	var face:MeshInstance3D=port.sign_plate.get_parent();ck(face.name=="SIGN_FACE" and port.sign_plate.text.contains("引潮"),"station one uses delivered physical sign")
	cues.service_required=true;cues.set_phase("docked",1)
	ck(port.layout.is_visible_in_tree() and not port.approach_dock.is_visible_in_tree() and port.work_lamps.size()==4 and port.work_lamps[0].is_visible_in_tree(),"landed yields approach rig and lights four service lamps")
	cues.set_phase("battle",1);ck(not port.layout.is_visible_in_tree(),"station hidden during combat")
	cues.set_phase("approach",2);ck(port.layout.get_instance_id()==id and port.sign_plate.text.contains("铜铃") and port.approach_dock.is_visible_in_tree(),"second station reuses layout and updates name")
	cues.service_required=false;cues.set_phase("docked",2);ck(not port.work_lamps[0].is_visible_in_tree(),"no fake repair indication")
	if DisplayServer.get_name()!="headless" and not OS.get_environment("SURFACE_QA_OUT").is_empty():
		var camera:=Camera3D.new();root.add_child(camera);camera.global_position=face.global_position+Vector3(0,0,27);camera.look_at(face.global_position);camera.make_current();var sun:=DirectionalLight3D.new();root.add_child(sun);sun.rotation_degrees=Vector3(-48,18,0)
		await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw;ck(root.get_texture().get_image().save_jpg(OS.get_environment("SURFACE_QA_OUT").path_join("nameplate.jpg"),0.94)==OK,"captured second sign")
	cues.free();print("PRODUCTION_PORT failures=",failures);quit(failures)
