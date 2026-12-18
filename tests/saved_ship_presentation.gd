extends SceneTree
## Compare saved scene resources and physical meshes, before and after runtime binding.
const ENTRY := "res://features/gameplay/playable.tscn"
const CAP := "短宽端环 · 封闭暗面"
var failures := 0
func _initialize(): go.call_deferred()
func ck(ok:bool, msg:String):
 if not ok: failures+=1; printerr("FAIL ",msg)
func pose(n: Node3D, base:Node) -> Transform3D:
 var x:=n.transform
 var p:=n.get_parent()
 while p != base:
  if p is Node3D: x=p.transform*x
  p=p.get_parent()
 return x
func go():
 var path=ENTRY
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--saved-scene="): path=arg.trim_prefix("--saved-scene=")
 var altered=path!=ENTRY
 var g=load(path).instantiate()
 var c=g.get_node_or_null("BridgeInterior")
 ck(c!=null,"cabin persisted"); if not c: g.free(); quit(1); return
 var ship=g.get_node("Ship");var eye=c.find_child("Bridge_Eye",true,false)
 var bow=ship.get_node("Main_Base/BowArt"); var tip=ship.find_child("Main_Muzzle",true,false)
 var ends=[tip]; var skins=[bow];var sockets={};var seen={};var count=0
 for s in ["Port","Starboard","Dorsal"]:
  var b=ship.get_node(s+"_Base");var sp=b.get_node("DefaultPointDefense");skins.append(sp);sockets[s.to_lower()+"_0"]=sp
  ends.append(sp.find_child("point_defense_Muzzle",true,false))
  ck(not ship.get_node(s+"_Base_001").visible,"second socket starts empty "+s)
 for skin in skins:
  for n in skin.find_children("*","MeshInstance3D",true,false):
   seen[n]=pose(n,g);count+=1
 var pre=[];for n in ends:pre.append(pose(n,g))
 var screen_ids=[];for k in ["Port","Fore","Dorsal","Starboard"]:screen_ids.append(c.find_child("Screen_"+k,true,false))
 ck(count==345 and c.scene_file_path.ends_with("player_bridge_interior.glb"),"saved 66+3x93 original art meshes and one cabin")
 if altered:
  ck(absf(c.position.x-0.37)<0.0001 and absf(ship.get_node("Starboard_Base").position.x-7.412851)<0.0001,"editor moves read back from disk")
  ck(absf(ends[2].position.y-0.171)<0.0001,"edited secondary muzzle persisted")
 root.add_child(g)
 ck(g.get_node("BridgeInterior")==c and g.camera.global_position.distance_to(eye.global_position)<0.0001,"same cabin drives eye")
 for i in 4:ck(screen_ids[i] in g._displays.values(),"same saved screen "+str(i))
 var worst=0.0
 for n in seen:
  ck(is_instance_valid(n) and n.is_inside_tree(),"saved mesh object reused")
  if is_instance_valid(n):
   var a:Transform3D=n.global_transform;var b:Transform3D=seen[n]
   worst=maxf(worst,maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z)))))
 ck(worst<0.00003,"all meshes retain saved poses, max="+str(worst))
 for i in 4:ck(ends[i].global_transform.is_equal_approx(pre[i]),"same muzzle object and pose "+str(i))
 ck(g.main_muzzle==tip and g.loadout_bridge.slots.size()==6,"seven live mounts")
 for k in sockets:
  var a=g.loadout_bridge.slots[k].adapter
  ck(a.model==sockets[k] and a.muzzles[0] in ends and a.model.get_child_count()>1,"same slot and muzzle "+k)
  var nmeshes=0
  for n in a.original_base.find_children("*","MeshInstance3D",true,false):
   if n.layers!=0 and n.is_visible_in_tree():nmeshes+=1
  ck(nmeshes==93,"no extra secondary surfaces "+k)
 var total=0;for n in ship.get_node("Main_Base").find_children("*","MeshInstance3D",true,false):
  if n.layers!=0 and n.is_visible_in_tree():total+=1
 ck(total==66,"no duplicate main")
 var k="starboard_0";var bridge=g.loadout_bridge;var adapter=bridge.slots[k].adapter
 ck(bridge.install("starboard",0,"rapid","gatling") and adapter.model!=sockets[k] and not sockets[k].is_inside_tree(),"replace without attached default")
 ck(bridge.uninstall("starboard",0) and adapter.model==null,"uninstall")
 ck(bridge.install("starboard",0,"point_defense","flak") and adapter.model==sockets[k] and adapter.muzzles[0]==ends[2],"refit restores saved model and marker")
 g._set_view(2);g._set_view(0);ck(g.camera.global_position.distance_to(eye.global_position)<0.0001,"return to authored eye")
 print("PRESENTATION path=",path," meshes=",count," max_pose_error=",worst," mounts=",1+bridge.slots.size()," failures=",failures)
 g.free();await process_frame;quit(failures)
