extends SceneTree
## Use a disposable checkpoint slot. Verify actual draw assets and mount registration, not just filenames in a catalog.
const UI=preload("res://tests/voyage_arrival.gd")
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,msg:String):
 if not v:failures+=1;push_error(msg)
func photo(id:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 ck(root.get_texture().get_image().save_jpg(OS.get_environment('DOCK_EVIDENCE').path_join(id+'.jpg'),0.91)==OK,'capture '+id)
func run():
 change_scene_to_file(ProjectSettings.get_setting('application/run/main_scene'));await scene_changed;await process_frame
 var g=current_scene;var ship=g.get_node('Ship');var ext=ship.get_node('PlayerExterior/Model');ck(ext.scene_file_path=='res://art_v01/models/player_hull.glb','fitted hull source')
 var caps={"Port_Base":"右前","Port_Base_001":"右后","Starboard_Base":"左前","Starboard_Base_001":"左后"}
 for base in caps:
  var cap=ext.find_child(caps[base]+' · 封板',true,false);var b:AABB=cap.global_transform*cap.get_aabb();var a:Vector3=b.get_center();a.y=b.end.y
  var gun=ship.get_node(base);var real:Vector3=gun.global_position;real.y=(gun.global_transform*gun.get_aabb()).position.y
  print('PAD ',base,' offset_m=',a.distance_to(real));ck(a.distance_to(real)<0.001,'art pad not seated '+base)
 ck(g.checkpoint.path.contains('station-checkpoint-tests'),'isolated path');g._start_trial_battle();for e in g.get_node('Interceptors').get_children():e.take_trial_damage(99999)
 g._advance_transit();g._advance_transit();await process_frame
 var ui=g.dock_console;var fit:Dictionary=g.loadout.duplicate(true);var saved:=FileAccess.get_sha256(g.checkpoint.path)
 ck(UI.press(ui,'Catalog'),'usable catalog button')
 for i in 16:
  var stage=ui.stage;var n=stage._exhibit;var id:String=ui.CATALOG.IDS[i];ck(ui.art_index==i and is_instance_valid(n) and n.is_visible_in_tree() and not stage._hull.visible,'visible '+id)
  if i==0:
   for entry in [['Hull','player_hull'],['BowDisplay','player_bow_visual'],['PortTopDisplay','player_top_visual'],['StarboardTopDisplay','player_top_visual']]:ck(n.get_node(entry[0]).scene_file_path.ends_with(entry[1]+'.glb'),'original assembly '+entry[0])
  else:ck(n.scene_file_path.begins_with('res://art_v01/combat/'),'actual delivered resource '+id)
  await process_frame;await photo('%02d-%s'%[i,id]);ck(UI.press(ui,'NextArt'),'page forward')
 ck(ui.art_index==0 and UI.press(ui,'Back') and ui.page=='berth' and ui.stage._hull.visible,'leave original design and return to operational hull')
 ck(g.loadout==fit and FileAccess.get_sha256(g.checkpoint.path)==saved,'catalog cannot equip, unlock or write save');print('FITTED_CATALOG items=16 failures=',failures);quit(failures)
