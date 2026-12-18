extends SceneTree
# Isolated diagnostic. All imports are instantiated at authored scale; no editor or input capture.
const OUT := "res://evidence/hull_v01/"
const MODELS := "res://art_v01/models/"
const A_GUN := [Vector3(0,1.210,-4.520), Vector3(-0.880,2.875,3.930),Vector3(0.880,2.875,3.930)]
const G_BASE := ["Main_Base","Dorsal_Base","Dorsal_Base_001"]
const DIRS := {"level":Vector2(0,0),"up":Vector2(0,40),"down":Vector2(0,-45),"left":Vector2(70,0),"right":Vector2(-70,0),"zenith":Vector2(0,85),"floor":Vector2(0,-85)}
var world := Node3D.new()
var hull: Node3D
var cabin: Node3D
var wb: Node3D
var cam: Camera3D
var guns: Array[Node3D] = []
var panes: Array[MeshInstance3D] = []
var old: Array[MeshInstance3D] = []
var windshield: MeshInstance3D
var bg: MeshInstance3D
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func model(path: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	world.add_child(n)
	return n

func bounds(m: MeshInstance3D) -> AABB:
	return m.global_transform * m.get_aabb()

func total(n: Node3D) -> AABB:
	var first := true
	var a := AABB()
	for m in n.find_children("*","MeshInstance3D",true,false):
		var b := bounds(m)
		a = b if first else a.merge(b)
		first=false
	return a

func face(mid: MeshInstance3D, top: bool) -> Vector3:
	var b := bounds(mid)
	var pos := b.get_center(); pos.y = b.end.y if top else b.position.y
	return pos

func capture(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im == null or im.save_png(OUT+id+".png") != OK:
		fails += 1
	else: print("FRAME ",id," ",im.get_size()," xyz=",cam.position," degrees=",cam.rotation_degrees)

func at_eye(angles: Vector2) -> void:
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.position=(wb.find_child("Bridge_Eye",true,false) as Node3D).global_position+Vector3.UP*0.1
	cam.rotation_degrees=Vector3(angles.y,angles.x,0)

func delta(key:String,a:Vector3,b:Vector3) -> void:
	print("MOUNT ",key," A=",a," whitebox=",b," required_delta=",b-a," metres=",a.distance_to(b))

func marker(p: Vector3, col: Color) -> MeshInstance3D:
	var m:=MeshInstance3D.new(); var s:=SphereMesh.new();s.radius=.16;s.height=.32;m.mesh=s
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=col; m.material_override=mat
	world.add_child(m);m.position=p;return m

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.add_child(world)
	print("RENDER ",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name())
	wb=model("res://assets/structure_whitebox.glb"); hull=model(MODELS+"player_hull.glb");cabin=model(MODELS+"player_bridge_interior.glb")
	for i in 3:
		var g:=model(MODELS+("player_bow_visual.glb" if i==0 else "player_top_visual.glb"));g.position=A_GUN[i];guns.append(g)
	# Read the shipped Camera3D node, not either artist review camera. Never run the gameplay script.
	var donor=(load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	cam=donor.get_node("PlayerCamera").duplicate() as Camera3D
	var env=donor.get_node("WorldEnvironment").duplicate();var sun=donor.get_node("Sun").duplicate();donor.free();world.add_child(env);world.add_child(sun);world.add_child(cam);cam.make_current()
	print("CAMERA fov=",cam.fov," near=",cam.near," far=",cam.far," raw eye=",wb.find_child("Bridge_Eye",true,false).global_position," interior eye=",cabin.find_child("Bridge_Eye",true,false).global_position)
	bg=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=90;sphere.height=180;bg.mesh=sphere
	var sh:=Shader.new();sh.code="shader_type spatial; render_mode unshaded,cull_disabled; void fragment(){vec2 p=UV*vec2(72.,36.); vec2 grid=abs(fract(p)-0.5); float line=1.-smoothstep(0.012,0.035,min(grid.x,grid.y)); ALBEDO=mix(vec3(0.11,0.34,0.50),vec3(0.68,0.87,0.89),line); }";var sm:=ShaderMaterial.new();sm.shader=sh;bg.material_override=sm;world.add_child(bg)
	print("BOUNDS hull ",total(hull)," cabin ",total(cabin)," keel ",bounds(wb.find_child("Hull_Keel",true,false)))
	print("NATIVE_SHAPES hull=",hull.find_children("*","CollisionShape3D",true,false).size()," cabin=",cabin.find_children("*","CollisionShape3D",true,false).size()," bow=",guns[0].find_children("*","CollisionShape3D",true,false).size()," top=",guns[1].find_children("*","CollisionShape3D",true,false).size())
	var pins: Array[MeshInstance3D]=[]
	for i in 3:
		var b:=wb.find_child(G_BASE[i],true,false) as MeshInstance3D;var target:=face(b,false); delta(G_BASE[i]+" bottom",guns[i].position,target)
		guns[i].position=target
		var ring: MeshInstance3D=guns[i].find_child("*转座外圈*",true,false);print("SEATED ",G_BASE[i]," visual_ring_bottom=",face(ring,false)," root_error_m=",target.distance_to(face(ring,false)))
		pins.append(marker(target,Color.ORANGE_RED));guns[i].position=A_GUN[i]
	for m in hull.find_children("*","MeshInstance3D",true,false):
		if "座舱" in str(m.name): old.append(m)
		if "连续烟蓝风挡" in str(m.name): windshield=m
		if "封板" in str(m.name):
			var a:=face(m,true);var side:="Port" if a.x<0 else "Starboard";var key:=side+"_Base"+("_001" if a.z>3 else "");var b:Node3D=wb.find_child(key,true,false);delta(key+" origin",a,b.global_position);pins.append(marker(b.global_position,Color.ORANGE_RED)); pins.append(marker(a,Color.AQUAMARINE))
	for m in cabin.find_children("*","MeshInstance3D",true,false):
		var mat=m.get_active_material(0)
		if mat is BaseMaterial3D and mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: panes.append(m)
	print("MATERIAL hull=",windshield.name," transp=",windshield.get_active_material(0).transparency," alpha=",windshield.get_active_material(0).albedo_color.a," cabin_panes=",panes.size()," alpha=",panes[0].get_active_material(0).albedo_color.a)
	for m in old: print("LEGACY_DECOR ",m.name," xyz=",m.global_position)
	wb.hide(); cabin.hide();bg.hide()
	for n in pins:n.hide()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=10.0;cam.position=Vector3(18,12,-10);cam.look_at(Vector3(0,1.4,0));await capture("external_authored")
	cabin.show();await capture("external_with_cabin")
	# Real whitebox meshes, ghosted only on this instance, no scaling.
	var ghost:=StandardMaterial3D.new();ghost.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;ghost.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ghost.albedo_color=Color(.3,.78,.95,.13)
	for m in wb.find_children("*","MeshInstance3D",true,false): m.material_override=ghost
	wb.show();cabin.hide();cam.position=Vector3(0,39,1);cam.rotation_degrees=Vector3(-90,0,0);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=42
	cam.rotation_degrees=Vector3(-90,90,0);cam.size=23.0
	for n in pins:n.show()
	await capture("registered_top");wb.hide()
	for n in pins:n.hide()
	for i in 3:guns[i].position=face(wb.find_child(G_BASE[i],true,false),false)
	cam.position=Vector3(17,10,-9);cam.look_at(Vector3(0,1,1));cam.size=14;await capture("whitebox_socket_guns")
	for i in 3:guns[i].position=A_GUN[i]
	cabin.show();bg.show()
	for key in DIRS:
		at_eye(DIRS[key]);await capture("raw_"+key)
		windshield.hide();await capture("no_windshield_"+key);windshield.show()
		hull.hide()
		for g in guns:g.hide()
		await capture("cabin_only_"+key);hull.show()
		for g in guns:g.show()
	at_eye(Vector2.ZERO);cam.position.y-=0.1;await capture("raw_marker_level")
	at_eye(Vector2(0,-30));await capture("decor_on")
	var old_screen:MeshInstance3D=hull.find_child("*座舱*主屏*",true,false);old_screen.hide();await capture("only_old_screen_removed");old_screen.show()
	for n in old:n.hide()
	await capture("decor_off");windshield.hide();await capture("inner_panes_only")
	for n in panes:n.hide()
	await capture("neither_pane");for n in panes:n.show()
	windshield.show();for n in old:n.show()
	at_eye(Vector2.ZERO)
	var trial_material:=windshield.get_active_material(0).duplicate() as BaseMaterial3D
	trial_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;trial_material.albedo_color=Color(.16,.40,.53,.08);windshield.material_override=trial_material
	trial_material.render_priority=-1;await capture("two_alpha_outer_first");trial_material.render_priority=1;await capture("two_alpha_outer_last");windshield.material_override=null
	# Test a camera-only fallback: shell + cosmetic guns remain present and visible to other cameras.
	for owner_node in [hull]+guns:
		for m in owner_node.find_children("*","MeshInstance3D",true,false):m.layers=2
	cam.set_cull_mask_value(2,false)
	for key in DIRS:
		at_eye(DIRS[key]);await capture("mask_"+key)
	cam.set_cull_mask_value(2,true)
	# Genuine runtime all-layer ray queries through unmodified assets. Positive control outside ship.
	var control:=StaticBody3D.new();var cs:=CollisionShape3D.new();cs.shape=BoxShape3D.new();control.add_child(cs);world.add_child(control);control.position=Vector3(120,0,0);control.name="PositiveControl"
	await physics_frame;await physics_frame
	for key in DIRS:
		at_eye(DIRS[key]);var p:=cam.position;var dir:=-cam.global_basis.z;print("NATIVE_RAY ",key," ",ray(p,p+dir*60))
	var hit=ray(Vector3(120,0,5),Vector3(120,0,-5));print("NATIVE_RAY control ",hit);if hit!="PositiveControl":fails+=1
	print("HULL_TRIAL_COMPLETE errors=",fails);quit(fails)

func ray(p:Vector3,q:Vector3) -> String:
	var query:=PhysicsRayQueryParameters3D.create(p,q);query.collide_with_areas=true;query.hit_from_inside=true
	var h:=world.get_world_3d().direct_space_state.intersect_ray(query)
	return "MISS" if h.is_empty() else str(h.collider.name)
