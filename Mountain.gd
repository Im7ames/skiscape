extends Node3D

const NAMES = ["Larch Meadow", "Col du Vent", "North Couloir"]
const GRADES = ["BLUE", "RED", "BLACK"]
const LENGTH = [760, 1020, 1240]
const WIDTH = [38.0, 29.0, 22.0]
const PITCH = [0.16, 0.28, 0.41]
const COLORS = [Color("#2478af"), Color("#d04937"), Color("#242d38")]
var course := 0
var terrain := Node3D.new()
var rider := Node3D.new()
var body := Node3D.new()
var camera := Camera3D.new()
var hud := Label.new()
var panel := PanelContainer.new()
var menu := VBoxContainer.new()
var touch := HBoxContainer.new()
var touch_keys := {}
var running := false
var elapsed := 0.0
var edge := 0.0
var heading := 0.0
var velocity := Vector2.ZERO
var pos := Vector2.ZERO
var hazards: Array[Dictionary] = []
var contact := "Groomed"
var skid := 0.0
var lean := 0.0
var skis: Array[MeshInstance3D] = []
const TRACK_LIMIT := 8192
var tracks := MultiMesh.new()
var track_count := 0
var track_cursor := 0
var last_tracks := PackedVector3Array()
var records := ConfigFile.new()

func center(d: float) -> float:
	return (12.0 + 6 * course) * sin(d / (77.0 - 9 * course)) + 6 * sin(d / 35.0)

func height_at(x: float, d: float) -> float:
	var offset := x - center(d)
	return -PITCH[course] * d + 1.8 * sin(d / 29.0) + 0.035 * offset * sin(d / 57.0) + 0.09 * pow(maxf(absf(offset) - WIDTH[course], 0), 1.35)

func piece(parent: Node3D, mesh: PrimitiveMesh, color: Color, where: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = where
	return node

func box(parent: Node3D, size: Vector3, color: Color, where: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return piece(parent, mesh, color, where)

func cone(parent: Node3D, radius: float, tall: float, color: Color, where: Vector3, sides: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = sides
	piece(parent, mesh, color, where)

func _ready() -> void:
	records.load("user://times.cfg")
	add_child(terrain)
	var track_node := MultiMeshInstance3D.new()
	var ribbon := QuadMesh.new()
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#b5cad7")
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ribbon.material = ink
	tracks.transform_format = MultiMesh.TRANSFORM_3D
	tracks.mesh = ribbon
	tracks.instance_count = TRACK_LIMIT
	tracks.visible_instance_count = 0
	track_node.multimesh = tracks
	track_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(track_node)
	add_child(rider)
	rider.add_child(body)
	for side in [-1, 1]:
		skis.append(box(rider, Vector3(0.13,0.07,1.75), Color("#e95424"), Vector3(side*0.20,0.06,0)))
		box(body, Vector3(0.19,0.63,0.25), Color("#20344a"), Vector3(side*0.19,0.43,0))
		box(body, Vector3(0.16,0.48,0.18), Color("#ed592e"), Vector3(side*0.36,0.95,-0.08)).rotation.x = -0.5
		box(body, Vector3(0.025,1.1,0.025), Color("#313f4f"), Vector3(side*0.40,0.54,0.14)).rotation.x = 0.45
	box(body, Vector3(0.54,0.65,0.34), Color("#f16131"), Vector3(0,1.0,-0.06))
	var helmet := SphereMesh.new()
	helmet.radius = 0.21
	helmet.height = 0.42
	piece(body, helmet, Color("#203044"), Vector3(0,1.50,-0.10))
	add_child(camera)
	camera.far = 3200
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-39,-32,0)
	light.shadow_enabled = true
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#4382ae")
	sky.sky_horizon_color = Color("#d8e6e9")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c6d8e9")
	env.ambient_light_energy = 0.70
	env.fog_enabled = true
	env.fog_density = 0.0015
	env.fog_light_color = Color("#cadde6")
	camera.environment = env
	add_child(hud)
	hud.position = Vector2(24,18)
	hud.add_theme_constant_override("outline_size",5)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	panel.position = Vector2(48, -180) + Vector2(0, get_viewport().get_visible_rect().size.y / 2)
	panel.add_theme_stylebox_override("panel", card(Color("#142d36ef"), Color("#7da9ac"), 2))
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,24)
	margin.add_child(menu)
	menu.add_theme_constant_override("separation",10)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	for key in ["Left","Brake","Tuck","Right","Pause"]:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = Vector2(88,54)
		touch.add_child(button)
		button.button_down.connect(func(): touch_keys[key] = true)
		button.button_up.connect(func(): touch_keys.erase(key))
		if key == "Pause":
			button.pressed.connect(pause_run)
	touch.position -= Vector2(226,72)
	build_course()
	reset_run()
	show_menu("SkiScape")

func card(fill: Color, accent: Color, stripe: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = accent
	style.border_width_left = stripe
	style.set_corner_radius_all(7)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func build_course() -> void:
	hazards.clear()
	for child in terrain.get_children():
		terrain.remove_child(child)
		child.queue_free()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [-210.0,-80.0,-WIDTH[course],0.0,WIDTH[course],80.0,210.0]
	for d in range(-40,LENGTH[course]+120,5):
		for j in range(cols.size()-1):
			var shade := 0.98 + 0.015 * sin(d*0.11)
			var color := Color("#f6fbff") if j in [2,3] else Color("#d6e4ee")
			for corner in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var dist := float(d + 5*corner.y)
				var x: float = center(dist) + cols[j+corner.x]
				surface.set_color(color.darkened(1.0-shade))
				surface.add_vertex(Vector3(x,height_at(x,dist),-dist))
	surface.generate_normals()
	var snow := MeshInstance3D.new()
	snow.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	snow.material_override = mat
	terrain.add_child(snow)
	var rng := RandomNumberGenerator.new()
	rng.seed = 105 + course
	for d in range(0,LENGTH[course]+60,15):
		for side in [-1,1]:
			var x: float = center(d) + side * (WIDTH[course] + rng.randf_range(6,46))
			var tall := rng.randf_range(5,12)
			cone(terrain,tall*0.25,tall,Color("#315b58"),Vector3(x,height_at(x,d)+tall/2,-d),8)
			if d % 45 == 0:
				x = center(d) + side * WIDTH[course]
				box(terrain,Vector3(0.12,1.9,0.12),COLORS[course],Vector3(x,height_at(x,d)+0.95,-d))
	for i in range(27):
		var angle := i * TAU / 27
		var peak := Vector3(cos(angle)*980,-170,-LENGTH[course]*0.55+sin(angle)*1050)
		var tall := rng.randf_range(320,650)
		cone(terrain,310,tall,Color("#8299ac"),peak,7)
		cone(terrain,110,tall*0.355,Color("#edf5fc"),peak+Vector3.UP*tall*0.322,7)
	populate_hazards(rng)
	var finish := float(LENGTH[course])
	for side in [-1,1]:
		var x: float = center(finish)+side*WIDTH[course]
		box(terrain,Vector3(0.3,5,0.3),Color("#df6037"),Vector3(x,height_at(x,finish)+2.5,-finish))
	box(terrain,Vector3(2*WIDTH[course],0.65,0.2),Color("#df6037"),Vector3(center(finish),height_at(center(finish),finish)+4.7,-finish))

func label_line(value: String, size_px: int) -> void:
	var line := Label.new()
	line.text = value
	line.add_theme_font_size_override("font_size",size_px)
	menu.add_child(line)

func show_menu(title: String) -> void:
	running = false
	touch.hide()
	touch_keys.clear()
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	label_line(title,40)
	label_line("Choose a piste",20)
	for i in range(3):
		var button := Button.new()
		var best := float(records.get_value("times",NAMES[i],0.0))
		button.text = "%s     %s\n%d m   /   %d m descent%s" % [GRADES[i],NAMES[i],LENGTH[i],roundi(height_on_course(i)),"   /   Best %.1f s" % best if best > 0 else ""]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_stylebox_override("normal",card(Color("#29434b"),COLORS[i].lightened(0.22),6))
		button.add_theme_stylebox_override("hover",card(Color("#3d5b60"),Color("#eab464"),6))
		menu.add_child(button)
		button.pressed.connect(start.bind(i))
	if DisplayServer.is_touchscreen_available():
		label_line("Hold the on-screen controls to edge, tuck or brake.",15)
	else:
		label_line("A / D   Edge      W   Tuck      S   Brake      Esc   Pause",15)
	panel.show()

func height_on_course(i: int) -> float:
	return PITCH[i]*LENGTH[i] - 1.8*sin(LENGTH[i]/29.0)

func start(i: int) -> void:
	if course != i:
		course = i
		build_course()
	reset_run()
	resume()

func resume() -> void:
	panel.hide()
	running = true
	touch.visible = DisplayServer.is_touchscreen_available()

func pause_run() -> void:
	if running:
		show_menu("Paused")
		var button := Button.new()
		button.text = "Resume run"
		menu.add_child(button)
		button.pressed.connect(resume)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if running:
			pause_run()
		elif menu.get_child(-1) is Button and menu.get_child(-1).text == "Resume run":
			resume()

func reset_run() -> void:
	last_tracks.clear()
	track_count = 0
	track_cursor = 0
	tracks.visible_instance_count = 0
	pos = Vector2(center(0),0)
	velocity = Vector2(0,2)
	heading = 0
	edge = 0
	elapsed = 0
	lean = 0
	skid = 0
	contact = "Groomed"
	update_pose(1)
	hud.text = ""

func held(key: Key, alternate: Key, name_: String) -> bool:
	return Input.is_key_pressed(key) or Input.is_key_pressed(alternate) or touch_keys.has(name_)

func _physics_process(dt: float) -> void:
	if not running:
		return
	elapsed += dt
	var steer := int(held(KEY_D,KEY_RIGHT,"Right")) - int(held(KEY_A,KEY_LEFT,"Left"))
	var braking := held(KEY_S,KEY_DOWN,"Brake") or Input.is_key_pressed(KEY_SPACE)
	var tuck := held(KEY_W,KEY_UP,"Tuck") and not braking
	# Cross the old edge quickly, then progressively load the new one.
	var roll_rate := 13.0 if edge*steer < 0 else 7.5
	edge = move_toward(edge,steer*1.03,roll_rate*dt)
	var gradient := Vector2(height_at(pos.x+0.5,pos.y)-height_at(pos.x-0.5,pos.y),height_at(pos.x,pos.y+0.5)-height_at(pos.x,pos.y-0.5))
	velocity -= gradient * (9.81/(1+gradient.length_squared())) * dt
	var speed := velocity.length()
	var soft: bool = absf(pos.x-center(pos.y)) > WIDTH[course]
	var grip_factor := 0.72 if soft else 1.0
	contact = "Loose snow" if soft else "Groomed"
	var rut_pull := 0.0
	var rut_slope := 0.0
	for hazard in hazards:
		var delta: Vector2 = pos - hazard.at
		delta.x -= delta.y * float(hazard.slope)
		if absf(delta.y) > hazard.length or absf(delta.x) > hazard.width:
			continue
		var weight := maxf(0,1.0 - (delta / Vector2(hazard.width,hazard.length)).length_squared())
		if weight <= 0:
			continue
		match hazard.kind:
			"Rock":
				show_menu("Rock strike")
				return
			"Ice":
				grip_factor *= lerpf(1.0,0.18,weight)
				contact = "Ice"
			"Ruts":
				rut_pull = weight
				rut_slope = hazard.slope
				contact = "Rutted snow"
	# Convert horizontal speed to surface speed and resolve ski forces in the tangent plane.
	var normal := Vector3(-gradient.x,1,-gradient.y).normalized()
	var motion := Vector3(velocity.x,velocity.dot(gradient),velocity.y)
	var ski := Vector3(sin(heading),gradient.dot(Vector2(sin(heading),cos(heading))),cos(heading)).normalized()
	var across := normal.cross(ski).normalized()
	var along := motion.dot(ski)
	var side_speed := motion.dot(across)
	var load_g := 9.81 * normal.y
	var engagement := smoothstep(0.025,0.42,absf(edge))
	var radius := 12.5 * cos(edge)
	var curvature := signf(edge) * engagement / radius
	var capacity := load_g * (0.22 + 1.65*sin(absf(edge))) * grip_factor
	# Blend a low-speed pivot into the carve. Limit yaw at speed so the skis
	# keep following the arc the available snow grip can actually support.
	var pivot := steer * 1.15 * (1.0-smoothstep(1.0,7.0,speed))
	var max_yaw := capacity / maxf(absf(along),1.0)
	var yaw_rate := clampf(along*curvature + pivot,-max_yaw,max_yaw)
	heading = wrapf(heading + yaw_rate*dt,-PI,PI)
	var demand := along*yaw_rate - side_speed*9.0
	var applied := clampf(demand,-capacity,capacity)
	motion += across * applied * dt
	# Turn force is perpendicular to travel in a clean carve; lateral slip dissipates energy.
	motion = motion.limit_length(sqrt(maxf(0.0,speed*speed + pow(velocity.dot(gradient),2) - minf(side_speed*side_speed,absf(side_speed)*capacity*dt))))
	velocity = Vector2(motion.x,motion.z)
	if rut_pull > 0:
		var groove := Vector2(rut_slope,1).normalized()
		var sideways := Vector2(groove.y,-groove.x)
		velocity -= sideways * velocity.dot(sideways) * (1-exp(-10.0*rut_pull*dt))
	skid = absf(side_speed)
	lean = lerpf(lean,atan2(applied,load_g),1-exp(-5*dt))
	var friction := 0.24 + (1.15 if soft else 0.0) + rut_pull*0.8 + (5.8*grip_factor if braking else 0.0)
	velocity = velocity.move_toward(Vector2.ZERO,(friction + speed*speed*(0.0018 if tuck else 0.0036))*dt)
	pos += velocity*dt
	stamp_tracks()
	update_pose(dt)
	hud.text = "%s   /   %s\n%02d km/h     %d° edge     %d m to finish\n%.1f s" % [GRADES[course],NAMES[course],roundi(velocity.length()*3.6),roundi(absf(rad_to_deg(edge))),maxi(0,LENGTH[course]-int(pos.y)),elapsed]
	hud.text += "\n%s   ·   %s" % [contact,"Skidding" if skid > 1.4 else ("Carving" if absf(edge)>0.36 else "Gliding")]
	if pos.y >= LENGTH[course] and absf(pos.x-center(pos.y)) <= WIDTH[course]:
		if elapsed < float(records.get_value("times",NAMES[course],INF)):
			records.set_value("times",NAMES[course],elapsed)
			records.save("user://times.cfg")
		show_menu("Finish   /   %.1f s" % elapsed)
	elif absf(pos.x-center(pos.y)) > WIDTH[course]+5 or pos.y < -25 or pos.y > LENGTH[course]+3:
		show_menu("Outside the course")

func update_pose(dt: float) -> void:
	rider.position = Vector3(pos.x,height_at(pos.x,pos.y),-pos.y)
	rider.rotation.y = -heading
	var forward := Vector2(sin(heading),cos(heading))
	var slope := height_at(pos.x+forward.x,pos.y+forward.y)-rider.position.y
	rider.rotation.x = atan(slope)
	body.rotation.z = -lean*0.72
	for ski in skis:
		ski.rotation.z = -edge
	body.position.y = -0.10*absf(sin(edge))
	body.rotation.x = -0.34 if held(KEY_W,KEY_UP,"Tuck") else -0.08
	var travel := velocity.normalized() if velocity.length_squared() > 0.25 else forward
	var behind := pos-travel*6.5
	var target := Vector3(behind.x,height_at(behind.x,behind.y)+3.0,-behind.y)
	camera.position = camera.position.lerp(target,1-exp(-8*dt))
	camera.look_at(rider.position+Vector3(travel.x*5,0.8,-travel.y*5))

func populate_hazards(rng: RandomNumberGenerator) -> void:
	var distance := 66.0
	var sequence := 0
	while distance < LENGTH[course]-40:
		var kind: String = ["Ruts","Rock","Ice"][sequence % 3]
		var width := rng.randf_range(1.0,1.65) if kind == "Rock" else rng.randf_range(2.3,4.2)
		var reach := width*0.84 if kind == "Rock" else rng.randf_range(4.2,7.0)
		var x: float = center(distance)+rng.randf_range(-0.73,0.73)*WIDTH[course]
		var at := Vector2(x,distance)
		var slope := (0.56 if sequence % 2 == 0 else -0.56) if kind == "Ruts" else 0.0
		hazards.append({"slope":slope,"kind":kind,"at":at,"width":width,"length":reach})
		var ground := Vector3(x,height_at(x,distance),-distance)
		if kind == "Rock":
			var stone := SphereMesh.new()
			stone.radial_segments = 7
			stone.rings = 3
			var rock := piece(terrain,stone,Color("#566064"),ground)
			rock.scale = Vector3(width*2,width*1.35,reach*2)
			rock.rotation.y = rng.randf_range(-0.3,0.3)
			var cap := piece(terrain,stone,Color("#e0e8e9"),ground+Vector3.UP*width*0.34)
			cap.scale = Vector3(width*1.72,width*0.72,reach*1.70)
			cap.rotation.y = rock.rotation.y
		else:
			snow_patch(at,width,reach,kind == "Ruts",slope)
		var signpost := Sprite3D.new()
		signpost.texture = load("res://icons/%s.svg" % kind.to_lower())
		signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		signpost.pixel_size = 0.040
		signpost.shaded = false
		signpost.visibility_range_end = 115
		terrain.add_child(signpost)
		signpost.position = ground + Vector3.UP*4.6
		sequence += 1
		distance += rng.randf_range(27,39) - 4*course

func snow_patch(at: Vector2, width: float, reach: float, rutted: bool, slope: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(14):
		for col in range(24):
			for corner in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var v: float = (row+corner.y)/7.0 - 1
				var u: float = (col+corner.x)/12.0 - 1
				var span := sqrt(maxf(0.001,1-v*v))
				var x := at.x+u*width*span+v*reach*slope
				var d := at.y+v*reach
				var ridge := pow(0.5+0.5*cos((u+0.06*sin(v*4))*PI*6),3)*span*(1-u*u)
				var lift := 0.07+0.29*ridge if rutted else 0.045
				var tint := Color("#839eaf").lerp(Color("#f0f6fa"),ridge) if rutted else Color("#abcbd9").lerp(Color("#d9e9ef"),absf(u*v))
				mesh.set_color(tint)
				mesh.add_vertex(Vector3(x,height_at(x,d)+lift,-d))
	mesh.generate_normals()
	var patch := MeshInstance3D.new()
	patch.mesh = mesh.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88 if rutted else 0.17
	patch.material_override = mat
	terrain.add_child(patch)


func stamp_tracks() -> void:
	var cross_ski := Vector2(cos(heading),-sin(heading))
	var tips := PackedVector3Array()
	for side in [-1,1]:
		var p: Vector2 = pos + cross_ski*side*0.20
		tips.append(Vector3(p.x,height_at(p.x,p.y)+0.052,-p.y))
	if last_tracks.is_empty():
		last_tracks = tips
		return
	if last_tracks[0].distance_squared_to(tips[0]) < 0.16:
		return
	for i in range(2):
		var segment := tips[i]-last_tracks[i]
		if segment.length_squared() < 0.0001:
			continue
		var across := segment.cross(Vector3.UP).normalized()
		var up := across.cross(segment).normalized()
		var width := 0.075 + minf(skid*0.035,0.20)
		tracks.set_instance_transform(track_cursor,Transform3D(Basis(across*width,segment,up),(tips[i]+last_tracks[i])*0.5))
		track_cursor = (track_cursor+1)%TRACK_LIMIT
		track_count = mini(TRACK_LIMIT,track_count+1)
		tracks.visible_instance_count = track_count
	last_tracks = tips
