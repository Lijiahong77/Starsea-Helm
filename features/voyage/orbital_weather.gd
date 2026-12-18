extends RefCounted
## Pure presentation: index follows the stop, never consumes tactical RNG.
## sea / rock / highlights / geology / ring inclination (zero = no rings).
const WORLDS := [
	["165782","42aaac","ded5a2",0,0], ["813e32","bc763e","ffd18b",1,18],
	["3e5183","8daec9","edf2ff",2,0], ["283a5d","78629e","e7a7bf",3,-22],
	["64859c","b7c3be","fff1d3",2,0], ["332d64","685e98","b1b6ea",0,0],
	["765931","bc9254","fff2ac",3,12], ["244e56","458368","cbc59b",0,0],
	["283d73","627fb0","c6e2e7",1,-16], ["505c77","839799","ececf8",2,0],
	["6b4b45","b07171","ffd2bd",3,0], ["315650","6eaba0","cde9c4",1,27]]
var globe: MeshInstance3D
var ring := MeshInstance3D.new()
var mist := MeshInstance3D.new()
var globe_mat := ShaderMaterial.new()
var ring_mat := ShaderMaterial.new()
var mist_mat := ShaderMaterial.new()
var opacity := 0.0
const CENTER := Vector3(-78, 32, -630)

func setup(host: Node3D, planet: MeshInstance3D) -> void:
	globe = planet; globe.top_level = true; globe.position = CENTER
	globe_mat.shader = preload("res://features/voyage/destination_planet.gdshader"); globe.material_override = globe_mat
	var disk := QuadMesh.new(); disk.size = Vector2(590,590)
	ring_mat.shader = preload("res://features/voyage/orbital_ring.gdshader"); disk.material = ring_mat
	ring.mesh = disk; ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; globe.add_child(ring)
	# Cloud is outside the cockpit; depth testing preserves hull, instruments and HUD.
	# It travels with the ship, enclosing the actual monitor cameras as well.
	var shell := SphereMesh.new();shell.radius=28;shell.height=56
	mist_mat.shader=preload("res://features/voyage/entry_cloud.gdshader");shell.material=mist_mat
	mist.mesh=shell;mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(mist);mist.hide()

func identify(stop: int) -> void:
	var row:Array=WORLDS[posmod(stop-1,WORLDS.size())]
	for i in 3: globe_mat.set_shader_parameter(["sea","rock","highland"][i],Color(row[i]))
	globe_mat.set_shader_parameter("geology",row[3]);globe_mat.set_shader_parameter("region",fmod(stop*0.37,36.0))
	ring.visible = row[4]!=0
	# Tilt the disc first, then roll the whole ellipse in the player's sky.
	ring.basis=Basis(Vector3.BACK,deg_to_rad(float(row[4])))*Basis(Vector3.RIGHT,deg_to_rad(65.0))
	ring_mat.set_shader_parameter("dust",Color(row[2]))

func color_sky(sky: ProceduralSkyMaterial, stop: int) -> void:
	var row:Array=WORLDS[posmod(stop-1,WORLDS.size())]
	sky.sky_top_color=Color("7294a2").lerp(Color(row[0]),0.55)
	sky.sky_horizon_color=Color("e2d6c2").lerp(Color(row[2]),0.47)
	sky.ground_horizon_color=sky.sky_horizon_color.darkened(0.07)

func cover(amount: float, drift: float) -> void:
	opacity=clampf(amount,0.0,1.0);mist.visible=opacity>0.001
	if mist.visible:
		mist_mat.set_shader_parameter("amount",opacity);mist_mat.set_shader_parameter("drift",drift)
