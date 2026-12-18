extends SceneTree
func _initialize(): run.call_deferred()
func run():
	for kind in ["interceptor","bomber","jammer","armored","drone_carrier","drone"]:
		var scene = load("res://art_v01/combat/enemy_"+kind+".glb").instantiate()
		root.add_child(scene)
		for mesh:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			print(kind," NODE ",mesh.name," origin=",mesh.global_position)
			for surface in mesh.mesh.get_surface_count():
				var verts:PackedVector3Array=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				var bounds:=AABB(mesh.to_global(verts[0]),Vector3.ZERO)
				var nose:=bounds.position
				for v in verts:
					var pt:=mesh.to_global(v)
					bounds=bounds.expand(pt)
					if pt.z>nose.z:nose=pt
				var rim := AABB(nose,Vector3.ZERO)
				for v in verts:
					var pt:=mesh.to_global(v)
					if pt.z >= nose.z-0.025:rim=rim.expand(pt)
				print("  ",mesh.mesh.surface_get_material(surface).resource_name," ",bounds," nose=",nose," front slice center=",rim.get_center())
		scene.free()
	quit()
