extends RefCounted

func build(game,rng: RandomNumberGenerator) -> void:
	var folds := FastNoiseLite.new()
	folds.seed = 814 + game.course
	folds.frequency = 0.0023
	var foliage := SurfaceTool.new()
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in range(7):
		var y := 0.12+tier*0.114
		var radius := 0.23*(1.0-tier/8.0)
		for branch in range(10):
			var a := branch*TAU/10+tier*1.4
			var length := radius*rng.randf_range(0.76,1.16)
			var tip := Vector3(cos(a)*length,y,-sin(a)*length)
			var left := Vector3(cos(a-0.6)*length*0.48,y+0.055,-sin(a-0.6)*length*0.48)
			var right := Vector3(cos(a+0.6)*length*0.48,y+0.055,-sin(a+0.6)*length*0.48)
			var crown := Vector3(0,y+0.20,0)
			for vertex in [left,tip,crown,tip,right,crown]:
				foliage.set_color(Color("#335653") if vertex == tip else Color("#a6bebc"))
				foliage.add_vertex(vertex)
	foliage.generate_normals()
	var mesh := foliage.commit()
	var bark := StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo = true
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,bark)
	var transforms: Array[Transform3D] = []
	for d in range(-24,game.LENGTH[game.course]+60,12):
		for side in [-1,1]:
			var clearing := folds.get_noise_2d(side*620,d*4)
			for j in range(2 if clearing < 0 else 5):
				var z := d+rng.randf_range(-9,9)
				var x: float = game.center(z)+side*(game.WIDTH[game.course]+rng.randf_range(7,100))
				var h := rng.randf_range(4.8,15)
				var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*h)
				transforms.append(Transform3D(basis,Vector3(x,game.height_at(x,z)-0.4,-z)))
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = mesh
	trees.instance_count = transforms.size()
	for i in range(transforms.size()):
		trees.set_instance_transform(i,transforms[i])
	var stand := MultiMeshInstance3D.new()
	stand.multimesh = trees
	game.terrain.add_child(stand)
