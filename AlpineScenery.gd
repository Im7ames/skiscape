extends RefCounted

var stone := FastNoiseLite.new()
var folds := FastNoiseLite.new()

func build(game, rng: RandomNumberGenerator) -> void:
	stone.seed = 527 + game.course
	stone.frequency = 0.0017
	stone.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	stone.fractal_octaves = 5
	folds.seed = 814 + game.course
	folds.frequency = 0.0023
	folds.fractal_octaves = 4
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := 155
	for row in range(215):
		for column in range(stride):
			var x := (column-77)*24.0
			var d := (row-76)*24.0
			var h := elevation(game,x,d)
			var dx := (elevation(game,x+5,d)-elevation(game,x-5,d))/10
			var dd := (elevation(game,x,d+5)-elevation(game,x,d-5))/10
			var normal := Vector3(-dx,1,dd).normalized()
			var weather := folds.get_noise_2d(x*2,d*2)
			var cover := smoothstep(0.59,0.84,normal.y+0.12*weather+0.07*normal.z)
			var rock := Color("#596372").lerp(Color("#9a938d"),clampf(0.42+weather,0,1))
			surface.set_color(rock.lerp(Color("#e4edf3"),cover))
			surface.set_normal(normal)
			surface.add_vertex(Vector3(x,h,-d))
			if row and column:
				var i := row*stride+column
				for index in [i-stride-1,i-1,i-stride,i-stride,i-1,i]:
					surface.add_index(index)
	var mountain := MeshInstance3D.new()
	mountain.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	mountain.material_override = material
	game.terrain.add_child(mountain)
	forest(game,rng)

func elevation(game,x: float,d: float) -> float:
	var end: float = game.LENGTH[game.course]
	var along := clampf(d,-30,end+100)
	var base: float = game.height_at(x,along)
	var edge_dist := absf(x-game.center(along))
	var beyond := absf(d-along)
	var distance := Vector2(edge_dist,beyond).length()
	var shoulder := smoothstep(135,750,distance)
	var relief := 500.0 + 530.0*stone.get_noise_2d(x*1.18,d*0.86) + 240.0*folds.get_noise_2d(x,d)
	# Sink the inner edge below the playable snow and join it beyond the piste.
	var blend := maxf(smoothstep(110,205,edge_dist),smoothstep(0,95,beyond))
	var floor_y: float = game.height_at(game.center(along),along)
	return lerpf(base-5.0,floor_y+shoulder*relief,blend)

func forest(game,rng: RandomNumberGenerator) -> void:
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
