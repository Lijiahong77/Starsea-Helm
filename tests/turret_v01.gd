extends SceneTree
## The eight art IDs are independent of the seven accepted battle loadouts.
## Geometry oracle: compare the rendered lip vertices, NOT a second copy of its marker.
const OUT := "res://evidence/turret_v01/"
const ARENA := preload("res://features/test_bench/arena.tscn")
const CAPS := {
	"point_defense": ["单管 · 八角外形"],
	"rapid": ["右下端 · 拉丝八面外壳", "左下端 · 拉丝八面外壳", "上端 · 拉丝八面外壳"],
	"heavy": ["单一粗八角 · 拉丝外壳与厚唇"],
	"spread": ["右端 · 短银唇与暗端面", "中端 · 短银唇与暗端面", "左端 · 短银唇与暗端面"],
	"anti_air": ["右 · 八角长端装饰壳", "左 · 八角长端装饰壳"],
	"anti_armor": ["单根矩形长端 · 封闭暗面"], "area": ["短粗端面 · 宽唇与深色封底"], "lance": ["长端及六角收口"],
}
var failed := 0
var graphical := false
var max_lip_error := 0.0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ",message)
		failed += 1

func check_lips(a, id: String) -> void:
	for i in CAPS[id].size():
		var part := a.model.find_child(CAPS[id][i], true, false) as MeshInstance3D
		check(part != null and part.get_parent() == a.pitch_joint, id+" physical barrel binding")
		if not part: continue
		var xf: Transform3D = a.muzzles[i].global_transform.affine_inverse() * part.global_transform
		var verts := PackedVector3Array()
		var front := INF
		for surface in part.mesh.get_surface_count():
			var arr: Array = part.mesh.surface_get_arrays(surface)
			for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				verts.append(p)
				front = minf(front,p.z)
		var lo := Vector2(INF,INF); var hi := -lo
		for p in verts:
			if p.z < front + 0.0008:
				lo = lo.min(Vector2(p.x,p.y)); hi = hi.max(Vector2(p.x,p.y))
		var err := Vector3((lo.x+hi.x)*0.5,(lo.y+hi.y)*0.5,front).length()
		max_lip_error = maxf(max_lip_error,err)
		check(err < 0.003 and (hi-lo).x > 0.1 and (hi-lo).y > 0.1, "%s[%d] cap centre/plane err %.6f span %s" % [id,i,err,hi-lo])

func exercise_pose(a, id: String) -> void:
	var pieces: Array = a.model.find_children("*","MeshInstance3D",true,false)
	var fixed: MeshInstance3D; var carriage: MeshInstance3D
	for p in pieces:
		if p.get_parent()==a.model: fixed=p
		if p.get_parent()==a.yaw_joint: carriage=p
	check(fixed != null and carriage != null and a.original_base.layers==0 and fixed.is_visible_in_tree(),id+" visible drawable groups; original base masked")
	if not fixed or not carriage: return
	var barrel: MeshInstance3D = a.model.find_child(CAPS[id][0],true,false)
	var yaw: float = a.original_yaw.rotation.y; var pitch: float = a.original_pitch.rotation.x
	a.sync_joints(); check_lips(a,id)
	var shoe_pose := fixed.global_transform; var bracket_pose := carriage.global_transform; var tube_pose := barrel.global_transform
	a.original_yaw.rotation.y += 0.7; a.sync_joints()
	check(fixed.global_transform.is_equal_approx(shoe_pose) and not carriage.global_transform.is_equal_approx(bracket_pose) and not barrel.global_transform.is_equal_approx(tube_pose),id+" yaw moves bracket + barrel only")
	bracket_pose=carriage.global_transform; tube_pose=barrel.global_transform
	a.original_pitch.rotation.x += 0.37; a.sync_joints()
	check(fixed.global_transform.is_equal_approx(shoe_pose) and carriage.global_transform.is_equal_approx(bracket_pose) and not barrel.global_transform.is_equal_approx(tube_pose),id+" elevation moves barrel only")
	check_lips(a,id)
	a.original_yaw.rotation.y=yaw; a.original_pitch.rotation.x=pitch; a.sync_joints()

func save_view(name_: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(OUT+name_+".jpg",0.91)==OK,name_+" screenshot")

func portrait(g,a,id:String) -> void:
	var photo := Camera3D.new(); g.add_child(photo)
	photo.fov=35; photo.near=.04
	var at: Vector3 = a.model.global_position+Vector3.UP*0.95
	var frame: Basis = a.yaw_joint.global_basis.orthonormalized()
	photo.global_position=at+frame*Vector3(4.8,2.1,-4.4)
	photo.look_at(at+frame*Vector3(0,0,-0.52)); photo.make_current()
	g.get_node("Overlay").hide()
	await save_view(id+"_mounted")
	g.get_node("Overlay").show();g.camera.make_current(); photo.free()

func check_shots(shots:Array,pose:Dictionary,cfg:Dictionary,source:String,id:String) -> void:
	var num:=int(cfg.get("pellet_count",1)); check(shots.size()==num,id+" shot count " +source)
	for i in shots.size():
		var shot=shots[i]; var dir:Vector3=pose.direction
		var fan:=deg_to_rad(float(cfg.get("fan_degrees",0.0)))
		if num>1: dir=dir.rotated(Vector3.UP,fan*(float(i)/(num-1)-0.5))
		check(shot.global_position.distance_to(pose.position)<0.0001 and shot.direction.dot(dir)>0.9999 and shot.auto_source==source,id+" real round at lip "+source)

func run() -> void:
	graphical=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	print("V01_TURRETS display=",DisplayServer.get_name()," GPU=",RenderingServer.get_video_adapter_name())
	var entry = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate(); root.add_child(entry)
	for sector in ["port","starboard","dorsal"]:
		var a = entry.loadout_bridge.slots[sector+"_0"].adapter
		check(a.model != null and a.model.scene_file_path.ends_with("turret_02_point_defense.glb") and a.model.is_visible_in_tree() and entry.loadout_bridge.slots[sector+"_0"].variant=="flak",sector+" starts with real flak")
		check(entry.loadout_bridge.slots[sector+"_1"].adapter.model==null,sector+" starts with empty second slot")
		entry._equip_model(sector,0,""); check(not a.original_base.visible and a.model==null, sector+" removal clears the physical gun")
		entry._equip_model(sector,0,"point_defense");check(a.model!=null and a.model.is_visible_in_tree(),sector+" real reinstallation")
	check(not entry.progression.is_variant_unlocked("anti_armor") and not entry.progression.is_variant_unlocked("lance"),"no new combat variant")
	entry.free()
	for id: String in CAPS:
		var g=ARENA.instantiate(); root.add_child(g)
		var a=g.loadout_bridge.slots.port_0.adapter
		var visual_only:=id=="anti_armor"
		if visual_only:
			g._equip_model("port",0,""); a.original_base.show()
			check(a.install(id) and g.loadout_bridge.config("port_0").is_empty() and g.loadout_bridge.prepare_fire("port_0",0,100,true).is_empty(),id+" presentation only")
		else:
			var weapon: String = "interference" if id=="lance" else id
			check(g.begin({"wave":0,"weapon":weapon,"growth":0,"auto_fire":false,"count":1,"enemy":"bomber","stationary":true,"distance":55}),id+" live range refit/start")
		check(a.model!=null and a.model.scene_file_path.ends_with("_"+id+".glb"),id+" imported v01 scene mounted")
		if a.model == null: g.free(); continue
		exercise_pose(a,id)
		if graphical:
			await portrait(g,a,id)
			if not visual_only: await save_view(id+"_takeover")
		if not visual_only:
			var pose:Dictionary=a.muzzle_pose(0); var cfg:Dictionary=g.loadout_bridge.config("port_0")
			var shots=g.get_node("TrialProjectiles"); var before:int=shots.get_child_count()
			if graphical:
				var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;root.push_input(ev,true);ev.pressed=false;root.push_input(ev,true)
			else: g._fire_sub_gun()
			check_shots(shots.get_children().slice(before),pose,cfg,"",id)
			before=shots.get_child_count(); g._main_control=false;g.trial_auto_enabled=true
			var auto_node=g.get_node("TrialAutoTurrets")
			g.sample.global_position+=Vector3(0,7,8)
			auto_node._physics_process(float(cfg.auto_fire_interval)+0.02)
			pose=a.muzzle_pose(0);check_shots(shots.get_children().slice(before),pose,cfg,"port_0",id)
			check_lips(a,id)
		print("MODEL ",id," meshes=",a.model.find_children("*","MeshInstance3D",true,false).size()," lips=",a.muzzles.size()," path=",("present only" if visual_only else "manual+auto")," cumulative_failures=",failed)
		g.free()
	print("V01_TURRETS_COMPLETE failures=",failed," max_lip_error_m=",max_lip_error)
	quit(1 if failed else 0)
