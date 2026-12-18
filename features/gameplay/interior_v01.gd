extends "res://features/gameplay/playable.gd"
## Only the voyage uses this presentation. The F2 arena replaces this root script
## with its own playable.gd subclass and keeps the original whitebox + rear feed.
@onready var cabin: Node3D = $BridgeInterior
@onready var bridge_eye: Node3D = cabin.find_child("Bridge_Eye", true, false)
const CABIN_LAYER := 19
const EXTERIOR_LAYER := 18
const STATIONS := {
	"port": ["Screen_Port", "FeedPort"], "fore": ["Screen_Fore", "FeedFore"],
	"dorsal": ["Screen_Dorsal", "FeedDorsal"], "starboard": ["Screen_Starboard", "FeedStarboard"],
}
## Independent fixed sector camera, not attached to the rotating main gun.
@export var fore_feed_position := Vector3(0, 6, -8)
@export_range(-30.0, 15.0, 0.5) var fore_feed_pitch_degrees := -5.0
var _displays := {}
var _pick_meshes := {}

func _apply_preview_colors(node: Node) -> void:
	# The base whitebox palette must not replace imported art materials.
	if not node.is_in_group("authored_turret") and not node.is_in_group("authored_exterior"):
		super._apply_preview_colors(node)

func _setup_live_feeds() -> void:
	# The saved cabin transform is authoritative; do not realign it on startup.
	camera.make_current()
	for piece: MeshInstance3D in cabin.find_children("*", "MeshInstance3D", true, false):
		piece.layers = 1 << (CABIN_LAYER - 1)
	# Keep gameplay mounts, joints, muzzle markers and their children untouched.
	# Old solid hull/bridge also crosses the transparent floor of the new cabin.
	for piece: MeshInstance3D in $Ship.find_children("*", "MeshInstance3D", true, false):
		var part := String(piece.name)
		if part.begins_with("Bridge_") or part.begins_with("Canopy_") or part.begins_with("Seat_") or part.begins_with("Console_") or part.begins_with("Monitor_") or part.begins_with("Screen_") or part.begins_with("Legend_") or part.begins_with("Hull_") or part.begins_with("Axis_") or "Shoulder" in part or "Sponson" in part or "Reserve" in part:
			piece.layers = 0 # Keep legacy controls, not their second hull/cabin draw.
		if part.begins_with("Legend_"):
			piece.hide() # As in the legacy runtime, not on the imported art.
	# Same four SubViewports/scheduler. FORE 02 is a real forward signal here;
	# key 5 still uses the unrelated rear observation pose in VIEWS[7].
	var fore := $LiveFeeds/FeedRear as SubViewport
	fore.name = "FeedFore"
	var fore_camera := fore.get_node("Camera3D") as Camera3D
	fore_camera.position = fore_feed_position
	fore_camera.rotation_degrees = Vector3(fore_feed_pitch_degrees, 0, 0)
	for station in STATIONS:
		var display := cabin.find_child(STATIONS[station][0], true, false) as MeshInstance3D
		var feed := $LiveFeeds.get_node(STATIONS[station][1]) as SubViewport
		feed.world_3d = get_viewport().world_3d
		feed.get_camera_3d().set_cull_mask_value(CABIN_LAYER, false)
		_feeds.append(feed)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = feed.get_texture()
		# Supplied UVs: +X is right; -Z is up the tilted display (V=0).
		display.material_override = mat
		_displays[station] = display
		_pick_meshes[station] = display.mesh.generate_triangle_mesh()

func _set_view(index: int) -> void:
	super._set_view(index)
	if index == 0:
		camera.global_position = bridge_eye.global_position
	camera.set_cull_mask_value(CABIN_LAYER, index == 0)
	camera.set_cull_mask_value(EXTERIOR_LAYER, index != 0)

func _screen_at_pointer(pointer: Vector2) -> String:
	if _view_index != 0: return ""
	var origin := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var nearest := INF
	var result := ""
	for station in _displays:
		var display: MeshInstance3D = _displays[station]
		var inv := display.global_transform.affine_inverse()
		var picker: TriangleMesh = _pick_meshes[station]
		# Test the art's actual bevelled outline, not the old rectangular quad.
		var hit := picker.intersect_ray(inv * origin, (inv.basis * direction).normalized())
		if hit.is_empty(): continue
		var distance := origin.distance_squared_to(display.to_global(hit.position))
		if distance < nearest:
			nearest = distance
			result = station
	return result

func _show_monitor_menu(sector: String, pointer: Vector2) -> void:
	if sector != "fore":
		super._show_monitor_menu(sector, pointer)
		return
	# FORE selects the existing bow/main station at its neutral look. Like the
	# other screens this does not capture a weapon or fire it; RMB still takes over.
	_sector = ""
	_set_view(0)
	_set_ui_mode(false)
	var message := "舰首主炮席 · 右键接管" if float(_turret_health.get("main", 0.0)) > 0 else "舰首主炮已失守 · 仅观察"
	_combat_notice(message, NoticeRank.ROUTINE, 1.5)
