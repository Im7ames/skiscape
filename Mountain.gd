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
	add_child(rider)
	rider.add_child(body)
	for side in [-1, 1]:
		box(rider, Vector3(0.13,0.07,1.75), Color("#e95424"), Vector3(side*0.20,0.06,0))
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
	panel.position.x = 48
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

func build_course() -> void:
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
	label_line(title,38)
	label_line("A / D   edge     W   tuck     S   brake     Esc   pause",16)
	for i in range(3):
		var button := Button.new()
		var best := float(records.get_value("times",NAMES[i],0.0))
		button.text = "%s   ·   %s   /   %d m%s" % [GRADES[i],NAMES[i],LENGTH[i],"   %.1f s" % best if best > 0 else ""]
		menu.add_child(button)
		button.pressed.connect(start.bind(i))
	panel.show()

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
	pos = Vector2(center(0),0)
	velocity = Vector2(0,2)
	heading = 0
	edge = 0
	elapsed = 0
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
	edge = move_toward(edge,steer*1.03,2.45*dt)
	var gradient := Vector2(height_at(pos.x+0.5,pos.y)-height_at(pos.x-0.5,pos.y),height_at(pos.x,pos.y+0.5)-height_at(pos.x,pos.y-0.5))
	velocity -= gradient * (9.81/(1+gradient.length_squared())) * dt
	var speed := velocity.length()
	var soft: bool = absf(pos.x-center(pos.y)) > WIDTH[course]
	var radius := 17.0*cos(edge)
	var rate := sin(edge)*speed/maxf(radius,1.0)
	heading = wrapf(heading + rate*dt,-PI,PI)
	var axis := Vector2(sin(heading),cos(heading))
	var lateral := Vector2(axis.y,-axis.x)
	var slip := velocity.dot(lateral)
	var grip := (3.0+12.5*absf(sin(edge))) * (0.72 if soft else 1.0)
	velocity -= lateral * clampf(slip,-grip*dt,grip*dt)
	var friction := 0.24 + (1.15 if soft else 0.0) + (5.8 if braking else 0.0)
	velocity = velocity.move_toward(Vector2.ZERO,(friction + speed*speed*(0.0018 if tuck else 0.0036))*dt)
	pos += velocity*dt
	update_pose(dt)
	hud.text = "%s   /   %s\n%02d km/h     %d° edge     %d m to finish\n%.1f s" % [GRADES[course],NAMES[course],roundi(velocity.length()*3.6),roundi(absf(rad_to_deg(edge))),maxi(0,LENGTH[course]-int(pos.y)),elapsed]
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
	body.rotation.z = -edge*0.60
	body.rotation.x = -0.34 if held(KEY_W,KEY_UP,"Tuck") else -0.08
	var travel := velocity.normalized()
	var behind := pos-travel*6.5
	var target := Vector3(behind.x,height_at(behind.x,behind.y)+3.0,-behind.y)
	camera.position = camera.position.lerp(target,1-exp(-8*dt))
	camera.look_at(rider.position+Vector3(travel.x*5,0.8,-travel.y*5))
