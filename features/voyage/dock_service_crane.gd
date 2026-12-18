extends RefCounted
## One complete art crane. The sampled clip owns the six moving joints; the
## carriage travel, reach and shoe offsets below adapt its work envelope only.
const CLIP := &"service_exchange"
const FPS := 24.0
const ORIGINAL_SEAT := Vector3(7.162851, 1.204979, 11.59908)
const GRIP_Y := 1.928205
const SHOE_INNER := 0.86957
var root: Node3D
var deck: Node3D
var anim: AnimationPlayer
var grip: Node3D
var trolley: Node3D
var hoist: Node3D
var left: Node3D
var right: Node3D
var ropes: Array[Node3D] = []
var home: Transform3D
var clamp_trolley: Vector3
var clamp_grip: Vector3
var frame := 1.0
var applied := false
var baseline: Array[Transform3D] = []
var moving: Array[Node3D] = []

func bind(layout: Node3D) -> void:
	deck = layout.get_node("rotary_deck"); root = deck.get_node("crane_assembly"); home = root.transform
	anim = root.find_child("AnimationPlayer", true, false)
	grip = root.find_child("GripCenter", true, false); trolley = root.find_child("Trolley_X", true, false)
	hoist = root.find_child("Hoist_Y", true, false); left = root.find_child("Jaw_L", true, false); right = root.find_child("Jaw_R", true, false)
	ropes.assign([root.find_child("Rope_A", true, false), root.find_child("Rope_B", true, false)])
	moving.assign([trolley, hoist, left, right, ropes[0], ropes[1]])
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(CLIP); anim.seek(15.0 / FPS,true)
	clamp_trolley = trolley.position; clamp_grip = root.to_local(grip.global_position)
	pose(1, 1, 1, Vector2.ZERO)

# (yaw, reach, mast height) retain a grounded foot. The aft dorsal sockets
# are reached from astern, the main from the bow, never across the cabin.
func station(key: String, seat: Vector3, grip_height: float) -> Transform3D:
	var yaw := 0.0; var reach := 1.0
	if key.begins_with("port"): yaw = PI
	elif key.begins_with("dorsal"): yaw = -PI/2; reach = 1.48
	elif key == "main": yaw = PI/2; reach = 1.65
	var mast := 1.0 + (seat.y + grip_height - GRIP_Y) / clamp_trolley.y
	var axes := Basis(Vector3.UP,yaw)
	var p := seat - axes * Vector3(clamp_grip.x*reach,0,clamp_grip.z)
	p.y = home.origin.y; p.z -= deck.position.z
	return Transform3D(axes.scaled_local(Vector3(reach,mast,1)),p)

# Move the retracted mechanism around the perimeter, not on a chord through
# the hull. Both endpoints are real deck-space transforms.
func transit(a: Transform3D, b: Transform3D, t: float) -> void:
	var p := a.origin; var q := b.origin
	var r0 := Vector2(p.x,p.z).length(); var r1 := Vector2(q.x,q.z).length()
	var outer := maxf(r0,r1)
	var r := lerpf(r0,outer,smoothstep(0,.22,t)) + (r1-outer)*smoothstep(.78,1,t)
	var k := smoothstep(.12,.88,t); var angle := lerp_angle(atan2(p.x,p.z),atan2(q.x,q.z),k)
	var rotation_y := lerp_angle(atan2(-a.basis.x.z,a.basis.x.x), atan2(-b.basis.x.z,b.basis.x.x),k)
	root.transform = Transform3D(Basis(Vector3.UP,rotation_y).scaled_local(a.basis.get_scale().lerp(b.basis.get_scale(),t)),Vector3(sin(angle)*r,p.y,cos(angle)*r))

func pose(source: float, raised: float, retracted: float, jaw: Vector2, head_adjust := 0.0) -> void:
	if applied:
		for i in moving.size(): moving[i].transform = baseline[i]
	frame = source; anim.seek((source - 1.0) / FPS,true)
	baseline.clear()
	for part in moving: baseline.append(part.transform)
	applied = true
	# Compensate mast/track reach: payload, slings, shoes and trolley stay 1:1.
	var scale_ := root.basis.get_scale(); trolley.scale = Vector3.ONE / scale_
	trolley.position.x = lerpf(trolley.position.x, -2.9 / scale_.x, retracted)
	var lift := lerpf(head_adjust, maxf(0,-1.35-hoist.position.y),raised)
	hoist.position.y += lift
	for rope in ropes:
		# Hold the top of the cable at its authored anchor, raise its bottom.
		var length_ := maxf(.05, 2.0 * (-rope.position.y+.15))
		rope.position.y += lift*.5; rope.scale.y *= maxf(.02, (length_-lift)/length_)
	left.position.z += jaw.x; right.position.z -= jaw.y

# Compute outside envelopes on the actual gun triangles in the clamp's central
# slab. Sliding the two real shoes independently accommodates asymmetric models.
func fitting(key: String, gun: Node3D, model_id: String) -> Dictionary:
	if key == "starboard_1" and model_id == "rapid" or gun.get_child_count() == 0:
		return {"y":GRIP_Y - ORIGINAL_SEAT.y,"jaw":Vector2.ZERO}
	var axes := station(key, Vector3.ZERO, 0).basis.orthonormalized().inverse()
	var top := -INF; var slab := PackedVector3Array()
	for m: MeshInstance3D in gun.get_children():
		var pts: PackedVector3Array = Transform3D(axes,Vector3.ZERO) * m.transform * m.mesh.get_faces()
		for p in pts: top = maxf(top,p.y)
		for i in range(0,pts.size(),3):
			var a := pts[i];var b := pts[i+1];var c := pts[i+2]
			if minf(a.x,minf(b.x,c.x)) > .22 or maxf(a.x,maxf(b.x,c.x)) < -.22: continue
			var poly := PackedVector3Array([a,b,c]);poly = _clip(poly,0,-.22,1);poly = _clip(poly,0,.22,-1)
			if poly.size()<3:continue
			for j in range(1,poly.size()-1):slab.append(poly[0]);slab.append(poly[j]);slab.append(poly[j+1])
	var y := maxf(.35,top-.62); var l := .12;var r := .12
	for i in range(0,slab.size(),3):
		var pts := _clip(PackedVector3Array([slab[i],slab[i+1],slab[i+2]]),1,y-.089,1)
		for p in pts: l=maxf(l,p.z);r=maxf(r,-p.z)
	return {"y":y,"jaw":Vector2(l,r) + Vector2.ONE*(.003-SHOE_INNER)}

func _clip(poly: PackedVector3Array, axis: int, edge: float, sign_: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	if poly.is_empty():return result
	var a := poly[-1];var inside := (a[axis]-edge)*sign_>=0.0
	for b in poly:
		var next := (b[axis]-edge)*sign_>=0.0
		if inside != next: result.append(a.lerp(b,(edge-a[axis])/(b[axis]-a[axis])))
		if next:result.append(b)
		a=b;inside=next
	return result
