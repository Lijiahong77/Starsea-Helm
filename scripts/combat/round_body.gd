extends MeshInstance3D
## Meshes are shared. Local -Z points downrange; a camera never rotates a friendly round.
## Profile rows are (axial position, radius, palette index), in visual metres only.
const PROFILES := {
	"standard": [[-.55,.025,2],[-.16,.24,2],[.10,.26,1],[.20,.22,0],[.40,.065,2],[.40,0,2]],
	"point_defense": [[-.20,0,2],[-.10,.13,2],[.02,.165,1],[.15,.12,0],[.19,0,2]],
	"rapid": [[-.48,0,2],[-.05,.095,2],[.17,.087,1],[.30,.045,0],[.30,0,2]],
	"heavy": [[-.48,.15,2],[-.32,.36,2],[-.17,.43,1],[.18,.43,0],[.27,.33,1],[.34,.28,0],[.34,0,2]],
	"spread": [[-.18,0,2],[.02,.14,1],[.16,0,0]],
	"area": [[-.36,0,2],[-.12,.25,2],[.08,.27,1],[.28,.15,0],[.34,0,2]],
	"interference": [[-.42,0,2],[-.09,.14,2],[.25,.13,0],[.34,0,2]],
	"anti_air": [[-.85,0,2],[-.47,.17,2],[-.35,.20,0],[.22,.20,1],[.50,.19,0],[.54,.11,2],[.64,.06,2],[.64,0,2]],
	"starburst": [[-.59,.08,2],[-.31,.37,2],[.09,.49,1],[.35,.34,0],[.43,.16,2],[.43,0,2]],
	"hostile": [[-.31,0,2],[-.05,.24,2],[.20,.17,1],[.28,0,2]],
	"jammer": [[-.15,0,2],[0,.15,1],[.15,0,2]]
}
# Longest wake and base radius; no wake is shown before actual travel.
const WAKES := {"standard":Vector2(1.0,.13), "point_defense":Vector2(.34,.065), "rapid":Vector2(.57,.055), "heavy":Vector2(1.1,.23), "anti_air":Vector2(4.8,.13),"starburst":Vector2(.85,.14)}
const COOL := [Color("346a82"),Color("69cdd6"),Color("e1ffec")]
const GOLD := [Color("8d604a"),Color("efb169"),Color("fff0bf")]
const HOT := [Color("9a2922"),Color("ff6b39"),Color("fff1bc")]
static var shapes:Dictionary={}
static var wake_meshes:Dictionary={}
var kind:String
var history:=PackedVector3Array()
var wake:Array[MeshInstance3D]=[]

static func create(parent:Node3D,id:String,axis:Vector3,label:String)->MeshInstance3D:
	var body= new()
	body.kind=id if PROFILES.has(id) else "standard"
	if not shapes.has(body.kind):shapes[body.kind]=_build(body.kind)
	body.mesh=shapes[body.kind];body.name=label
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	body.global_basis=Basis.looking_at(axis,Vector3.RIGHT if absf(axis.y)>.99 else Vector3.UP)
	return body

static func _point(row:Array,ang:float,id:String)->Vector3:
	var radius:float=row[1]
	if id=="starburst":radius*=.72+.28*cos(3.*ang)
	return Vector3(cos(ang)*radius,sin(ang)*radius,row[0])

static func _build(id:String)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;st.set_material(mat)
	var profile:Array=PROFILES[id]
	var colors:Array=HOT if id in ["hostile","jammer"] else (GOLD if id in ["heavy","starburst","area","anti_air"] else COOL)
	for j in profile.size()-1:
		for i in 12:
			var angle:=TAU*i/12.;var next:=TAU*(i+1)/12.
			var a:=_point(profile[j],angle,id);var b:=_point(profile[j],next,id)
			var c:=_point(profile[j+1],angle,id);var d:=_point(profile[j+1],next,id)
			var shade:=.78+.22*(.5+.5*cos(angle+1.))
			if id=="starburst" and i%4==2:shade*=.40
			for v:Vector3 in [a,b,c,b,d,c]:
				var row:Array=profile[j] if v==a or v==b else profile[j+1];st.set_color(colors[int(row[2])]*shade);st.add_vertex(v)
	if id=="area":_collar(st,0,.42,.045,false,colors[2])
	if id=="interference":
		_collar(st,-.14,.29,.032,true,colors[2]);_collar(st,.15,.33,.034,true,colors[1])
	if id=="anti_air":
		for i in 4:
			var side:=Vector3(cos(TAU*i/4.),sin(TAU*i/4.),0.)
			for v:Vector3 in [side*.16+Vector3.BACK*.03,side*.43+Vector3.BACK*.54,side*.16+Vector3.BACK*.43]:st.set_color(colors[1]);st.add_vertex(v)
	st.index();return st.commit()

static func _collar(st:SurfaceTool,z:float,r:float,t:float,gaps:bool,col:Color):
	for i in 24:
		if gaps and i%8<2:continue
		for j in 4:
			for ij:Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var a:=TAU*ij.x/24.;var b:=TAU*ij.y/4.;var radius:=r+t*cos(b)
				st.set_color(col);st.add_vertex(Vector3(radius*cos(a),radius*sin(a),z+t*sin(b)))

static func _wake_shape(warm:bool, taper:int)->Mesh:
	var key:=taper + (32 if warm else 0)
	if not wake_meshes.has(key):
		var cone:=CylinderMesh.new()
		cone.top_radius=1.;cone.bottom_radius=taper/16.;cone.height=1.;cone.radial_segments=8;cone.rings=0
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=Color("ffc78c") if warm else Color("92d7ce")
		cone.material=m;wake_meshes[key]=cone
	return wake_meshes[key]

func _segment(index:int)->MeshInstance3D:
	if index<wake.size():return wake[index]
	var s:=MeshInstance3D.new();s.top_level=true;s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s);wake.append(s);return s

func moved(start:Vector3,finish:Vector3):
	if not WAKES.has(kind) or start.is_equal_approx(finish):return
	var budget:Vector2=WAKES[kind];var max_segments:=5 if kind=="anti_air" else 1
	history.insert(0,start)
	if history.size()>max_segments:history.resize(max_segments)
	var available:=0.;var from:=finish
	for past in history:
		available+=from.distance_to(past);from=past
	var span:=minf(available,budget.x)
	from=finish;var remaining:=span;var used:=0
	for past in history:
		var edge:=from-past;var length:=minf(remaining,edge.length())
		if length<.00001:break
		var dir:=edge.normalized();var width:=budget.y*remaining/span
		var basis:=Basis(Quaternion(Vector3.UP,dir)).scaled_local(Vector3(width,length,width))
		var segment:=_segment(used)
		segment.mesh=_wake_shape(kind in ["anti_air","heavy","starburst"],roundi(16.*(remaining-length)/remaining))
		segment.global_transform=Transform3D(basis,from-dir*length*.5)
		wake[used].show();used+=1;remaining-=length;from=past
	for i in range(used,wake.size()):wake[i].hide()
