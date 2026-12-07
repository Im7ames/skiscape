extends RefCounted

const NAVY := Color("#213549")
const SHELL := Color("#c74b2c")
const DARK := Color("#192732")
var game
var legs: Array[Dictionary] = []
var torso := Node3D.new()
var crouch := 0.0

func oval(parent: Node3D, size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	var part: MeshInstance3D = game.piece(parent,sphere,color,at)
	part.scale = size
	return part

func link(part: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := (b-a).normalized()
	var cross_axis := axis.cross(Vector3.FORWARD).normalized()
	part.transform = Transform3D(Basis(cross_axis*radius,axis*(b.distance_to(a)+0.09),cross_axis.cross(axis)*radius),(a+b)*0.5)

func build(owner) -> void:
	game = owner
	game.body.add_child(torso)
	oval(torso,Vector3(0.54,0.68,0.37),SHELL,Vector3(0,0.22,0))
	oval(torso,Vector3(0.46,0.28,0.32),NAVY,Vector3(0,-0.035,0.02))
	oval(torso,Vector3(0.22,0.26,0.22),DARK,Vector3(0,0.56,-0.025))
	oval(torso,Vector3(0.31,0.32,0.34),Color("#e5e7d9"),Vector3(0,0.68,-0.06))
	oval(torso,Vector3(0.317,0.073,0.344),DARK,Vector3(0,0.65,-0.061))
	oval(torso,Vector3(0.27,0.10,0.10),Color("#456c78"),Vector3(0,0.65,-0.20))
	for side: int in [-1,1]:
		var ski := Node3D.new()
		game.rider.add_child(ski)
		ski.position = Vector3(side*0.185,0.045,0)
		var base: MeshInstance3D = game.box(ski,Vector3(0.108,0.039,1.53),Color("#d45e37"),Vector3.ZERO)
		var tip := oval(ski,Vector3(0.137,0.05,0.36),Color("#df7044"),Vector3(0,0.045,-0.82))
		tip.rotation.x = 0.25
		game.box(base,Vector3(0.10,0.07,0.41),DARK,Vector3(0,0.065,0))
		oval(ski,Vector3(0.16,0.19,0.34),Color("#d8d9cc"),Vector3(0,0.17,-0.035))
		oval(ski,Vector3(0.16,0.28,0.19),DARK,Vector3(0,0.25,0.02))
		for y in [0.19,0.27]:
			game.box(ski,Vector3(0.157,0.023,0.11),Color("#9aa7a4"),Vector3(0,y,-0.024))
		var thigh := oval(game.body,Vector3.ONE,NAVY,Vector3.ZERO)
		var shin := oval(game.body,Vector3.ONE,Color("#304556"),Vector3.ZERO)
		var shoulder := Vector3(side*0.21,0.41,0)
		var elbow := Vector3(side*0.33,0.16,0.035)
		var hand := Vector3(side*0.32,0.13,-0.24)
		link(oval(torso,Vector3.ONE,SHELL,shoulder),shoulder,elbow,0.17)
		link(oval(torso,Vector3.ONE,SHELL,elbow),elbow,hand,0.14)
		oval(torso,Vector3(0.135,0.14,0.16),DARK,hand)
		var pole: MeshInstance3D = game.box(torso,Vector3(0.016,1.10,0.016),Color("#57636c"),hand+Vector3(side*0.055,-0.46,0.28))
		pole.rotation = Vector3(-0.53,0,side*0.10)
		oval(pole,Vector3(0.08,0.013,0.08),DARK,Vector3(0,-0.49,0))
		legs.append({"side":side,"ski":ski,"thigh":thigh,"shin":shin})
	pose(0,0,false,1)

func pose(edge: float, lean: float, tuck: bool, dt: float) -> void:
	crouch = lerpf(crouch,1.0 if tuck else 0.0,1-exp(-6*dt))
	var hip := Vector3(0.24*sin(lean),0.88-0.19*crouch-0.11*absf(sin(edge)),0.09+0.08*crouch)
	torso.position = hip
	torso.rotation = Vector3(-0.19-0.48*crouch,0,-lean*0.42)
	for leg in legs:
		var side: int = leg.side
		var ankle := Vector3(side*0.185,0.29,0.01)
		var joint := hip+Vector3(side*0.135,0,0)
		var knee := ankle.lerp(joint,0.50)+Vector3(0.115*sin(edge),0,-0.17-0.08*crouch-0.055*side*sin(edge))
		link(leg.thigh,joint,knee,0.213)
		link(leg.shin,knee,ankle,0.18)
		leg.ski.rotation.z = -edge*0.74
