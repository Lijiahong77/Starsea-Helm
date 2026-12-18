extends Node3D
## A disposable render-only impression of Ship, in the actual stationary port.
## No rig scripts, collision objects, loadout or save state are duplicated.
const HIDDEN := Vector2(-9999, -9999)
const VIEW_YAW := 0.56
const HOME := -1.56
const DECK := -3.95
const RIG := preload("res://features/turrets/v01_rig.gd")
@export var overview_distance := 46.0
@export var detail_distance := 13.0
@export_range(0.0, 10.0, 0.1) var idle_degrees_per_second := 3.0
var _g
var _eye: Camera3D
var _prior_eye: Camera3D
var _ship: Node3D
var _prior_visible := true
var _table: Node3D
var _hull: Node3D
var _mounts := {} # key -> transient presentation nodes, never equipment IDs
var _hull_hit: TriangleMesh
var _active := false
var _low_motion := false
var _focus := ""
var _hover := ""
var _yaw := HOME
var _yaw_goal := HOME
var _elevation := 0.48
var _elevation_goal := 0.48
var _distance := 46.0
var _target := Vector3.ZERO
var _idle_delay := 0.0
var _preview: Node3D
var _exhibit: Node3D
var _operation := ""
var _skip := false
var _generation := 0
const DOCK := preload("res://service_port_c_v01/dock_layout.tscn")
const SERVICE := preload("res://features/voyage/dock_service_crane.gd")
@export_range(0.7, 2, 0.05) var exchange_speed := 1.45
var _layout: Node3D
var _crane: SERVICE
var _held: Node3D
var _work_frame := 0.0

func setup(g) -> void:
	_g = g
	_ship = g.get_node("Ship")
	process_priority = 70
	set_process(false)

func enter() -> void:
	if _active: return
	_active = true
	_prior_eye = get_viewport().get_camera_3d()
	_prior_visible = _ship.visible
	_table = Node3D.new(); _table.name = "DockTurntable"; add_child(_table)
	_hull = Node3D.new(); _table.add_child(_hull)
	var bases := {"main": _g.main_yaw.get_parent()}
	for key in _g.loadout_bridge.slots:
		bases[key] = _g.loadout_bridge.slots[key].adapter.original_base
	var inverse := global_transform.affine_inverse()
	for piece: MeshInstance3D in _ship.get_node("PlayerExterior").find_children("*", "MeshInstance3D", true, false):
		# Same fitted shell and pads as the exterior cameras; guns follow the live loadout.
		_copy_piece(piece, _hull, inverse)
	_hull_hit = _triangles(_hull)
	_layout = DOCK.instantiate(); add_child(_layout)
	_crane = SERVICE.new(); _crane.bind(_layout)
	for key: String in bases:
		var base: Node3D = bases[key]
		var seat := Node3D.new(); seat.name = key; _table.add_child(seat)
		seat.position = to_local(base.global_position)
		var radius := 1.85 if key == "main" else 1.18
		var bed := _cylinder(seat, radius, 0.20, Color("38494b")); bed.position.y = -0.25
		var rim := _ring(seat, radius * 0.91, radius, Color("a4b4a8")); rim.position.y = -0.13
		_mounts[key] = {"base": base, "seat": seat, "rim": rim, "gun": null, "hit": null, "radius": radius}
		_sync_gun(key)
		if _g.last_damage_report.get(key, {}).get("status", "") in ["lost", "damaged"]:
			var lamp := _ring(seat, radius + 0.1, radius + 0.19, Color("ffd381")); lamp.position.y = -0.12
	_ship.hide() # Visibility only. The entire combat tree stays in its original pose.
	_eye = Camera3D.new(); _eye.name = "BerthCamera"; add_child(_eye)
	_eye.set_cull_mask_value(19, false); _eye.fov = 42.0; _eye.far = 1600.0
	_focus = ""; _hover = ""; _yaw = HOME; _yaw_goal = HOME; _elevation_goal = 0.48
	_idle_delay = 0.65; _apply_camera(1.0); _eye.make_current(); set_process(true)

func leave() -> void:
	if not _active: return
	_active = false; _generation += 1; set_process(false)
	_ship.visible = _prior_visible
	if is_instance_valid(_prior_eye) and _prior_eye.is_inside_tree(): _prior_eye.make_current()
	_eye.free(); _eye = null
	_table.free(); _table = null; _preview = null; _held = null
	_layout.free(); _layout = null; _crane = null
	_mounts.clear(); _hull_hit = null; _operation = ""; _exhibit = null

func _exit_tree() -> void:
	if _active and is_instance_valid(_ship): leave()

func _process(dt: float) -> void:
	if not _active: return
	if not _eye.current: _eye.make_current()
	_idle_delay = maxf(0, _idle_delay - dt)
	if not _low_motion and _focus.is_empty() and _hover.is_empty() and _idle_delay <= 0:
		_yaw_goal = wrapf(_yaw_goal + deg_to_rad(idle_degrees_per_second) * dt, -PI, PI)
	_apply_camera(1.0 if _low_motion else 1.0 - exp(-9.0 * dt))

func _apply_camera(weight: float) -> void:
	_yaw = lerp_angle(_yaw, _yaw_goal, weight); _table.rotation.y = _yaw; _crane.deck.rotation.y = _yaw
	_elevation = lerpf(_elevation, _elevation_goal, weight)
	var aim := Vector3(0, 0.5, 0)
	if _mounts.has(_focus): aim = to_local(_mounts[_focus].seat.global_position) + Vector3.UP * 0.65
	if is_instance_valid(_held):
		# Keep the lifted hardware and the vacated seat in the same view.
		aim = aim.lerp(to_local(_held.global_position) + Vector3.UP * 0.9, 0.58)
	_target = _target.lerp(aim, weight)
	_distance = lerpf(_distance, overview_distance if _focus == "" else detail_distance, weight)
	var direction := Vector3(sin(VIEW_YAW)*cos(_elevation), sin(_elevation), cos(VIEW_YAW)*cos(_elevation))
	var right := Vector3(cos(VIEW_YAW), 0, -sin(VIEW_YAW))
	var size := get_viewport().get_visible_rect().size
	var framing := _target + right * (_distance * tan(deg_to_rad(_eye.fov * 0.5)) * size.aspect() * 0.25)
	_eye.position = framing + direction * _distance; _eye.look_at(to_global(framing))

func focus_slot(key: String) -> void:
	if not _active or _operation != "" or (key != "" and not _mounts.has(key)): return
	close_exhibit()
	_clear_preview(); _focus = key; _hover = ""; _idle_delay = 0.65
	if key == "": _elevation_goal = 0.48
	else:
		var side: Vector3 = _mounts[key].seat.position
		if key.begins_with("dorsal"): side = Vector3(signf(side.x)*0.65, 0, 1)
		elif key != "main": side = Vector3(signf(side.x), 0, -0.36)
		_yaw_goal = VIEW_YAW - atan2(side.x, side.z)
		_elevation_goal = 0.75 if key.begins_with("dorsal") else 0.48
	if _low_motion: _apply_camera(1.0)
	_color_rims()

func orbit_drag(delta: Vector2) -> void:
	if not _active or _operation != "": return
	_yaw_goal = wrapf(_yaw_goal - delta.x * 0.009, -PI, PI)
	_elevation_goal = clampf(_elevation_goal + delta.y * 0.004, 0.22, 1.08)
	_idle_delay = 2.5; _apply_camera(1.0)

func set_hover(key: String) -> void:
	if not _active: return
	_hover = key if _mounts.has(key) else ""; _color_rims()

func set_reduced_motion(enabled: bool) -> void:
	_low_motion = enabled
	if enabled and _active: _apply_camera(1.0)

func _color_rims() -> void:
	for key in _mounts:
		var mat: StandardMaterial3D = _mounts[key].rim.material_override
		mat.albedo_color = Color("ffcf77") if key in [_hover, _focus] else Color("a4b4a8")

# Trace actual render triangles in render-proxy space. No combat collision
# layers or physics tick are needed. Only facing side sockets accept hits.
func _facing(key: String) -> bool:
	if not (key.begins_with("port") or key.begins_with("starboard")): return true
	var seat: Node3D = _mounts[key].seat
	return signf(seat.position.x) * (_table.to_local(_eye.global_position).x - seat.position.x) > 0.0

func _hit(mesh: TriangleMesh, frame: Node3D, start: Vector3, end: Vector3) -> float:
	if not mesh: return INF
	var result := mesh.intersect_segment(frame.to_local(start), frame.to_local(end))
	return INF if result.is_empty() else start.distance_to(frame.to_global(result.position))

func _front(start: Vector3, end: Vector3) -> String:
	var near := _hit(_hull_hit, _hull, start, end)
	var id := ""
	for key in _mounts:
		var row: Dictionary = _mounts[key]
		var d := _hit(row.hit, row.seat, start, end)
		if d < near:
			near = d; id = key if _facing(key) else ""
	return id

func marker_position(key: String) -> Vector2:
	if not _active or not _mounts.has(key) or not _facing(key): return HIDDEN
	var row: Dictionary = _mounts[key]; var seat: Node3D = row.seat
	var target := seat.global_position + Vector3.UP * (0.75 if row.gun.get_child_count() > 0 else -0.11)
	if _eye.is_position_behind(target): return HIDDEN
	var origin := _eye.global_position; var depth := origin.distance_to(target)
	# The mount's own gun is a valid hit, not a blocker. Extraneous geometry
	# in front of it (including the hull) must block the label and the click.
	var end := target + origin.direction_to(target) * 0.04
	var own := minf(depth, _hit(row.hit, seat, origin, end))
	if _hit(_hull_hit, _hull, origin, end) < own - 0.04: return HIDDEN
	for other in _mounts:
		if other != key and _hit(_mounts[other].hit, _mounts[other].seat, origin, end) < own - 0.04: return HIDDEN
	var uv := _eye.unproject_position(target)
	return uv if get_viewport().get_visible_rect().has_point(uv) else HIDDEN

func pick_slot(screen: Vector2) -> String:
	if not _active or not _operation.is_empty() or is_instance_valid(_exhibit) or not get_viewport().get_visible_rect().has_point(screen): return ""
	var start := _eye.project_ray_origin(screen)
	var found := _front(start, start + _eye.project_ray_normal(screen)*160.0)
	if found != "": return found
	# Small visible empty shoes still get a modest pointer target.
	var nearest := 13.0
	for key in _mounts:
		var at := marker_position(key); var d := at.distance_to(screen)
		if at != HIDDEN and d < nearest: found = key; nearest = d
	return found

func _copy_piece(piece: MeshInstance3D, parent: Node3D, inverse: Transform3D) -> void:
	if not piece.mesh or piece.layers == 0: return
	var copy := MeshInstance3D.new(); copy.name = piece.name; copy.mesh = piece.mesh; copy.material_override = piece.material_override
	for i in piece.get_surface_override_material_count():
		copy.set_surface_override_material(i, piece.get_surface_override_material(i))
	parent.add_child(copy); copy.transform = inverse * piece.global_transform

func _sync_gun(key: String) -> void:
	var row: Dictionary = _mounts[key]; var seat: Node3D = row.seat
	if is_instance_valid(row.gun): row.gun.free()
	var gun := Node3D.new(); gun.name = "InstalledArt"; seat.add_child(gun); row.gun = gun
	var source: Node3D = row.base if key == "main" else _g.loadout_bridge.slots[key].adapter.model
	if source:
		var inverse := Transform3D(global_basis, row.base.global_position).affine_inverse()
		if source is MeshInstance3D: _copy_piece(source, gun, inverse)
		for piece: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_copy_piece(piece, gun, inverse)
	row.hit = _triangles(seat)

func _triangles(frame: Node3D) -> TriangleMesh:
	var faces := PackedVector3Array(); var inv := frame.global_transform.affine_inverse()
	for piece: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
		if not piece.mesh: continue
		faces.append_array((inv * piece.global_transform) * piece.mesh.get_faces())
	if faces.is_empty(): return null
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX] = faces
	var surface := ArrayMesh.new(); surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface.generate_triangle_mesh()

func _paint(color: Color, unlit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = color; m.roughness = 0.77
	if unlit: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _piece(parent: Node3D, mesh: Mesh, color: Color, unlit := false) -> MeshInstance3D:
	var vis := MeshInstance3D.new(); vis.mesh = mesh; vis.material_override = _paint(color, unlit); parent.add_child(vis); return vis

func _cylinder(parent: Node3D, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new(); mesh.radial_segments = 64; mesh.rings = 0; mesh.top_radius = radius; mesh.bottom_radius = radius; mesh.height = height
	return _piece(parent, mesh, color)

func _ring(parent: Node3D, inner: float, outer: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new(); mesh.inner_radius = inner; mesh.outer_radius = outer; mesh.rings = 64; mesh.ring_segments = 6
	return _piece(parent, mesh, color, true)

func preview_slot(key: String, id: String) -> void:
	_clear_preview()
	if not _active or _operation != "" or _focus != key or key == "main" or not _mounts.has(key): return
	if id == "interference": id = "lance"
	if not RIG.TYPES.has(id): return
	var row: Dictionary = _mounts[key]; var base: Node3D = row.base
	_preview = RIG.TYPES[id].art.instantiate(); row.seat.add_child(_preview)
	_preview.basis = global_basis.inverse() * base.global_basis
	_preview.position.y = (base.get_aabb().position.y if base is MeshInstance3D else 0.0) + 0.4
	var mat := _paint(Color(0.25, 0.92, 0.89, 0.28), true); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for m: MeshInstance3D in _preview.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _clear_preview() -> void:
	if is_instance_valid(_preview): _preview.free()
	_preview = null

func close_exhibit():
	if not is_instance_valid(_exhibit):return
	_exhibit.free(); _exhibit=null; _hull.show()
	for n in ["crane_assembly","cradle_fore","cradle_aft"]: _crane.deck.get_node(n).show()
	for row in _mounts.values():row.seat.show()

func exhibit(id:String):
	if not _active or _operation!="":return
	focus_slot(""); _exhibit=preload("res://features/voyage/art_catalog.gd").model(id)
	if not _exhibit:return
	_hull.hide()
	for n in ["crane_assembly","cradle_fore","cradle_aft"]: _crane.deck.get_node(n).hide()
	for row in _mounts.values():row.seat.hide()
	_table.add_child(_exhibit)
	var bounds:=AABB();var first:=true;var inverse:=_exhibit.global_transform.affine_inverse()
	for mesh:MeshInstance3D in _exhibit.find_children("*","MeshInstance3D",true,false):
		var b:AABB=(inverse*mesh.global_transform)*mesh.get_aabb();bounds=b if first else bounds.merge(b);first=false
	# Uniform display fit only; actors and saved socket data are never touched.
	var k:=minf(32.0/maxf(0.01,bounds.size[bounds.size.max_axis_index()]),12.0/maxf(0.01,bounds.size.y))
	_exhibit.scale=Vector3.ONE*k;_exhibit.position=Vector3(-bounds.get_center().x*k,DECK-bounds.position.y*k,-bounds.get_center().z*k)
	_yaw_goal=HOME if not id in preload("res://features/enemies/enemy_art_v01.gd").MODELS else HOME+PI
	_apply_camera(1.0)

func _gun_type(key: String) -> String:
	return "main" if key == "main" else str(_g.loadout_bridge.slots[key].adapter.model_id)

func _sample(f: float, raised: float, slide: float, fit: Dictionary) -> void:
	_work_frame = f
	_crane.pose(f,raised,slide,fit.jaw,fit.y - (SERVICE.GRIP_Y-SERVICE.ORIGINAL_SEAT.y))

func _source(a: float, b: float, fit: Dictionary) -> void:
	await _phase((b-a)/(SERVICE.FPS*exchange_speed), func(t: float): _sample(lerpf(a,b,t),0,0,fit),false)

# Sample the exact boundary before invoking each event, including on a dropped
# frame, reduced motion or skip. Never put equipment commands in animation tracks.
func run_install(key: String, commit: Callable) -> bool:
	if not _active or _operation != "" or not _mounts.has(key) or not commit.is_valid(): return false
	if _focus != key: focus_slot(key)
	_clear_preview(); _operation = key; _skip = false
	var generation := _generation
	var row: Dictionary = _mounts[key]; var seat: Node3D = row.seat
	var gun: Node3D = row.gun
	var fit := _crane.fitting(key,gun,_gun_type(key))
	var normal_height := SERVICE.GRIP_Y-SERVICE.ORIGINAL_SEAT.y
	var dest := _crane.station(key,seat.position,normal_height)
	var home := _crane.home
	var travel := not home.is_equal_approx(dest)
	if travel:
		await _phase(1.1,func(t:float): _crane.transit(home,dest,t); _sample(1,1,1,fit))
		if generation != _generation: return false
	_crane.root.transform = dest
	await _phase(.42,func(t:float): _sample(1,1,1-t,fit))
	if generation != _generation: return false
	await _phase(.42,func(t:float): _sample(1,1-t,0,fit))
	if generation != _generation: return false
	await _source(1,16,fit)
	if generation != _generation: return false
	var held_pose := _crane.grip.global_transform.affine_inverse()*seat.global_transform
	if gun.get_child_count()>0:
		gun.reparent(_crane.grip,true); _held=gun
	await _source(16,56,fit)
	if generation != _generation: return false
	# F56: the outgoing piece is clear of the hull. Hand over visibly at the
	# service bay, atomically: no dark frame and no doubled model on the shoe.
	var ok: bool = commit.call() if commit.is_valid() else false
	if generation != _generation: return ok
	if ok:
		_held = null; _sync_gun(key); gun = row.gun
		if gun.get_child_count()>0:
			var incoming := _crane.fitting(key,gun,_gun_type(key))
			held_pose.origin.y -= float(incoming.y)-float(fit.y)
			fit = incoming; _sample(56,0,0,fit)
			gun.reparent(_crane.grip,false); gun.transform=held_pose; _held=gun
	# Rejected work returns the SAME outgoing art, without altering the adapter.
	await _source(56,98,fit)
	if generation != _generation: return ok
	if is_instance_valid(_held):
		_held.reparent(seat,false); _held.transform=Transform3D.IDENTITY; _held=null
	row.hit = _triangles(seat)
	await _source(98,112,fit)
	if generation != _generation: return ok
	await _phase(.42,func(t:float): _sample(112,t,0,fit))
	if generation != _generation: return ok
	await _phase(.42,func(t:float): _sample(112,1,t,fit))
	if generation != _generation: return ok
	var neutral := {"y":normal_height,"jaw":Vector2.ZERO}
	if travel:
		await _phase(1.1,func(t:float): _crane.transit(dest,home,t); _sample(1,1,1,neutral))
		if generation != _generation: return ok
	_crane.root.transform=home; _sample(1,1,1,neutral)
	_operation=""; _work_frame=0; _color_rims(); return ok

func _phase(seconds: float, apply: Callable, ease := true) -> void:
	var elapsed := 0.0; var generation := _generation
	if _low_motion or _skip: apply.call(1.0); return
	apply.call(0.0)
	while elapsed < seconds:
		await get_tree().process_frame
		if generation != _generation: return
		if _skip or _low_motion: break
		elapsed += get_process_delta_time()
		var t := minf(1.0,elapsed/seconds)
		apply.call(smoothstep(0.0,1.0,t) if ease else t)
	apply.call(1.0)

func skip_install() -> void:
	if not _operation.is_empty(): _skip = true

