extends SceneTree
## -- <evidence-dir> --station-checkpoint-test=<private-name>
## Controlled dock and unlocks; the console itself owns each real work order.
var g
var ui
var stage
var failures := 0
var out := ""
var bin: FileAccess
var geo := {}
var samples := []
const OLD := {"main":"standard","port_0":"point_defense","port_1":"rapid","starboard_0":"heavy","starboard_1":"rapid","dorsal_0":"area","dorsal_1":"anti_air"}
const NEW := {"main":"beam","port_0":"heavy","port_1":"anti_air","starboard_0":"area","starboard_1":"point_defense","dorsal_0":"interference","dorsal_1":"rapid"}
func _initialize(): run.call_deferred()
func ck(ok:bool, message:String):
 if not ok: failures+=1;push_error(message)
func capture(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 ck(root.get_texture().get_image().save_jpg(out.path_join(id+".jpg"),.94)==OK,"capture "+id)
func part(m:MeshInstance3D,group:String,items:Array):
 if not m.mesh or not m.is_visible_in_tree() or m.layers==0:return
 var id:=str(m.mesh.get_instance_id());var t:=m.global_transform
 if not geo.has(id):
  var v:=m.mesh.get_faces();geo[id]=[bin.get_position(),v.size()];bin.store_buffer(v.to_byte_array())
 items.append([id,str(m.name),group,[t.basis.x.x,t.basis.x.y,t.basis.x.z,0,t.basis.y.x,t.basis.y.y,t.basis.y.z,0,t.basis.z.x,t.basis.z.y,t.basis.z.z,0,t.origin.x,t.origin.y,t.origin.z,1]])
func sample(key:String,tag:String):
 if not bin:return
 var items:=[];var gun:Node3D=stage._mounts[key].gun
 for m:MeshInstance3D in stage._crane.root.find_children("*","MeshInstance3D",true,false):
  if not gun.is_ancestor_of(m):part(m,"pad" if str(m.name).contains("夹垫") else "metal",items)
 for m:MeshInstance3D in stage._hull.get_children():part(m,"hull",items)
 for k:String in stage._mounts:
  for m:MeshInstance3D in stage._mounts[k].gun.get_children():part(m,"gun" if k==key else "neighbor",items)
 samples.append([key,tag,stage._work_frame,items]);print("SAMPLE ",key," ",tag," F",stage._work_frame," held=",stage._held!=null)
func run():
 var args:=OS.get_cmdline_user_args();if args.size()>0 and not args[0].begins_with("--"):out=args[0]
 change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;await process_frame;g=current_scene
 if not g.checkpoint.path.contains("station-checkpoint-tests"):push_error("requires isolated checkpoint");quit(1);return
 g.progression.crisis_cleared=24;g.progression.active=false
 for key:String in OLD:
  if key=="main":continue
  var a:=key.split("_");g._equip_model(a[0],int(a[1]),OLD[key])
 g._set_voyage_phase("docked");ui=g.dock_console;stage=ui.stage
 if not out.is_empty() and DisplayServer.get_name()=="headless":bin=FileAccess.open(out.path_join("surfaces.f32"),FileAccess.WRITE)
 var base:Node3D=stage._layout.get_node("base_fixed");var fixed:=base.global_transform
 ck(stage._layout.scene_file_path=="res://service_port_c_v01/dock_layout.tscn" and stage._crane.anim.has_animation("service_exchange"),"art provenance")
 await process_frame;await capture("live-overview")
 for key:String in OLD:
  ui.select(key);ui._choose(NEW[key]);ck(not ui.main_action.disabled,"unlocked "+key)
  for i in 45:await process_frame
  var row:Dictionary=stage._mounts[key];var old_id:int=row.gun.get_instance_id();var seen:={};var prev:=0.0
  ui._install()
  for i in 640:
   await process_frame
   if not ui.busy:break
   var f:float=stage._work_frame;var tag:=""
   if not seen.has("transit") and i==22:tag="transit"
   for pair in [[16.0,"grip"],[42.0,"lift"],[56.0,"exchange"],[78.0,"return"],[98.0,"seat"],[112.0,"release"]]:
    if f>=float(pair[0]) and prev<float(pair[0]):tag=pair[1]
   if not tag.is_empty() and not seen.has(tag):
    seen[tag]=true;sample(key,tag)
    if tag in ["grip","lift","exchange","return"]:
     ck(row.gun==stage._held and row.gun.get_parent()==stage._crane.grip and row.gun.is_visible_in_tree(),key+" attached "+tag)
     ck((row.gun.get_instance_id()==old_id)==(f<56),key+" handoff "+tag)
    if tag=="grip":ck(row.gun.global_position.distance_to(row.seat.global_position)<.03,key+" clamp still on seat")
    if tag=="exchange":ck(row.gun.global_position.y-row.seat.global_position.y>3.25,key+" exchange raised")
    if tag=="seat":ck(row.gun.get_parent()==row.seat and row.gun.transform.is_equal_approx(Transform3D.IDENTITY),key+" snap to actual seat")
    if tag in ["grip","exchange","seat"]:await capture(key+"-"+tag)
   prev=f
  ck(seen.size()==7 and not ui.busy and ui._installed(key)==NEW[key],key+" completed; events="+str(seen))
  ck(stage._crane.root.transform.is_equal_approx(stage._crane.home) and stage._crane.trolley.position.x>-3 and stage._crane.hoist.position.y> -1.4,"retracted then parked "+key)
  ck(base.global_transform.is_equal_approx(fixed) and is_equal_approx(stage._crane.deck.rotation.y,stage._table.rotation.y),"turntable without base "+key)
 if bin:
  bin.close();var file:=FileAccess.open(out.path_join("surfaces.json"),FileAccess.WRITE);file.store_string(JSON.stringify({"geo":geo,"samples":samples}));file.close()
 stage.exhibit("ship");ck(stage._exhibit!=null and not stage._crane.root.visible,"exhibit clear");await capture("live-exhibit");stage.close_exhibit();ck(stage._crane.root.visible,"exhibit restore")
 var calls:=[0];stage.run_install("port_1",func():calls[0]+=1;return true);await process_frame;stage.leave();await process_frame
 ck(calls[0]==0 and g.get_node("Ship").visible,"leave before F56 cancels command")
 print("SERVICE_DOCK sockets=",OLD.size()," failures=",failures);g.queue_free();await process_frame;await process_frame;quit(failures)
