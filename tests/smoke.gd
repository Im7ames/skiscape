extends SceneTree

func _initialize() -> void:
	call_deferred("check_courses")

func check_courses() -> void:
	var game = load("res://Mountain.tscn").instantiate()
	root.add_child(game)
	for index in range(3):
		game.start(index)
		for tick in range(360):
			game._physics_process(1.0/120)
		if not game.running or game.pos.y <= 6 or game.velocity.length() <= 2:
			printerr("Check 1 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
			quit(1)
			return
		game.touch_keys["Right"] = true
		for tick in range(90):
			game._physics_process(1.0/120)
		if game.heading <= 0 or game.velocity.x <= 0:
			printerr("Check 2 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
			quit(2)
			return
		game.pause_run()
		if game.running:
			printerr("Check 3 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
			quit(3)
			return
		if game.track_count < 2 or game.hazards.size() < 18:
			printerr("Check 4 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
			quit(4)
			return
		for kind in ["Ruts","Ice","Rock"]:
			game.start(index)
			if game.track_count != 0:
				printerr("Check 5 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
				quit(5)
				return
			for hazard in game.hazards:
				if hazard.kind == kind:
					game.pos = hazard.at
					break
			game._physics_process(1.0/120)
			if kind == "Ruts":
				game.velocity = Vector2(0,9)
				for tick in range(30):
					game._physics_process(1.0/120)
				if absf(game.velocity.x) < 1.0:
					printerr("Crossing a rut failed to deflect the skier")
					quit(10)
					return
			if (kind == "Rock" and game.running) or (kind == "Ice" and game.contact != "Ice") or (kind == "Ruts" and game.contact != "Rutted snow"):
				printerr("Check 6 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
				quit(6)
				return
	game.start(0)
	game.velocity = Vector2(0,8)
	game.touch_keys["Right"] = true
	for tick in range(18):
		game._physics_process(1.0/120)
	var entry_angle: float = game.velocity.angle_to(Vector2.DOWN)
	if entry_angle < deg_to_rad(5):
		printerr("Travel direction responded too slowly to steering")
		quit(7)
		return
	for tick in range(72):
		game._physics_process(1.0/120)
	if game.heading < deg_to_rad(43) or game.pos.x < 2:
		printerr("Holding an edge failed to produce a rounded arc")
		quit(8)
		return
	game.touch_keys.erase("Right")
	game.touch_keys["Left"] = true
	for tick in range(24):
		game._physics_process(1.0/120)
	var switch_angle: float = game.velocity.angle()
	for tick in range(12):
		game._physics_process(1.0/120)
	if game.edge >= 0 or game.velocity.angle() <= switch_angle:
		printerr("Countersteering failed to reverse the travel arc")
		quit(9)
		return
	game.start(0)
	game.velocity = Vector2(9,0)
	game.update_pose(1.0/120)
	if game.camera_yaw <= 0 or game.camera_yaw > 2.0/120:
		printerr("A sudden lateral slide exceeded the chase camera turn limit")
		quit(11)
		return
	var previous_yaw: float = game.camera_yaw
	game.velocity = Vector2.ZERO
	game.update_pose(1.0/120)
	if game.camera_yaw != previous_yaw:
		printerr("Camera direction changed while stopped")
		quit(12)
		return
	print("Piste, hazard, track, linked-turn and camera checks passed.")
	quit()
