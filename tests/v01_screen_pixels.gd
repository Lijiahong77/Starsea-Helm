extends SceneTree
## Black-box visual oracle: inspect the real cockpit render rather than just its material references.
const OUT := "D:/GameProject/Starsea Helm Player Art v01 Integration/evidence/"
const PORTS := ["Port", "Fore", "Dorsal", "Starboard"]
const CENTERS := [Color.CYAN, Color.MAGENTA, Color.YELLOW, Color.WHITE]
const QUADS := [Color.RED, Color.LIME, Color.BLUE, Color(1,.5,0)]
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, s: String) -> void:
	print("PASS " if ok else "FAIL ",s)
	if not ok: failures += 1
func draw_some() -> void:
	for n in 14: await RenderingServer.frame_post_draw
func rect(feed: SubViewport, pos: Vector2, extent: Vector2, tint: Color) -> ColorRect:
	var c := ColorRect.new()
	c.position=pos; c.size=extent; c.color=tint; c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	feed.add_child(c)
	return c
func near_color(a: Color,b: Color) -> bool:
	return maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))) < 0.28
func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK: quit(1); return
	await scene_changed
	var game = current_scene
	await draw_some()
	root.get_texture().get_image().save_png(OUT+"v01-neutral.png")
	if "--baseline" in OS.get_cmdline_user_args():
		print("BASELINE_CAPTURE")
		quit(); return
	var model: Node3D
	for node in game.find_children("*","Node3D",true,false):
		if node.scene_file_path.ends_with("player_bridge_interior.glb"): model=node; break
	if model == null: push_error("New cabin not found in actual game"); quit(1); return
	var centers := PackedVector3Array()
	var screens: Array[MeshInstance3D] = []
	var avg := Vector3.ZERO
	for k in PORTS:
		var screen := model.find_child("Screen_"+str(k),true,false) as MeshInstance3D
		if not screen: push_error("Missing "+str(k));quit(1);return
		screens.append(screen)
		var center: Vector3 = screen.to_global(screen.get_aabb().get_center()); avg+=center; centers.append(center)
	var cam: Camera3D=game.camera
	cam.look_at(avg/centers.size(),Vector3.UP) # Diagnostic glance only; no camera translation or change of FOV.
	await draw_some()
	root.get_texture().get_image().save_png(OUT+"v01-desk-live.png")
	var overlays: Array[Control]=[]
	var changes: Array[Control]=[]
	var used := {}
	for feed: SubViewport in game._feeds:
		var fc:=feed.get_camera_3d()
		var aim:Vector3=-fc.global_basis.z.normalized()
		var idx: int
		if aim.x < -0.6: idx=0
		elif aim.x > 0.6: idx=3
		elif aim.z < -0.6: idx=2 if fc.global_position.y >= 8.0 or "dorsal" in str(feed.name).to_lower() else 1
		else: print("unused feed ",feed.name," dir=",aim);continue
		print("QA_FEED ",PORTS[idx]," ",feed.name," origin=",fc.global_position," dir=",aim)
		used[idx]=true
		var sz:=Vector2(feed.size)
		for i in 4: overlays.append(rect(feed,Vector2(i%2,i>>1)*sz*.5,sz*.5,QUADS[i]))
		var center_rect:=rect(feed,sz*.39,sz*.22,CENTERS[idx]);overlays.append(center_rect);changes.append(center_rect)
	check(used.size()==4,"four distinct camera directions/positions: port, fore, dorsal and starboard")
	await draw_some()
	var img:=root.get_texture().get_image()
	img.save_png(OUT+"v01-direction-chart.png")
	var points:=PackedVector2Array()
	var px_scale:=Vector2(img.get_size())/root.get_visible_rect().size
	for i in 4:
		var bounds:=Rect2(cam.unproject_position(centers[i]),Vector2.ZERO)
		var vertices:=screens[i].mesh.get_faces()
		for v:Vector3 in vertices: bounds=bounds.expand(cam.unproject_position(screens[i].to_global(v)))
		var c:=cam.unproject_position(centers[i]); points.append(c*px_scale)
		var colors:=PackedStringArray()
		var passed:=true
		for j in 5:
			var point:=c
			var want: Color=CENTERS[i]
			if j<4:
				point+=Vector2(-1 if j%2==0 else 1,-1 if j<2 else 1)*bounds.size*.19
				want=QUADS[j]
			var pixel:=Vector2i(point*px_scale)
			if not Rect2i(Vector2i.ZERO,img.get_size()).has_point(pixel): passed=false;continue
			var got:=img.get_pixelv(pixel); colors.append(got.to_html(false));passed=passed and near_color(got,want)
		check(passed,"physical "+PORTS[i]+" TL/TR/BL/BR and source ID at center: "+",".join(colors))
	for el in changes: el.color=Color(.1,.1,.1)
	await draw_some()
	var later:=root.get_texture().get_image()
	for i in 4:
		var pos:=Vector2i(points[i]);check(Rect2i(Vector2i.ZERO,later.get_size()).has_point(pos) and near_color(later.get_pixelv(pos),Color(.1,.1,.1)),PORTS[i]+" refresh reached physical display")
	for c in overlays: c.queue_free()
	print("ART_SCREEN_PIXELS failures=",failures)
	quit(failures)
