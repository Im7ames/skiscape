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
			if (kind == "Rock" and game.running) or (kind == "Ice" and game.contact != "Ice") or (kind == "Ruts" and game.contact != "Rutted snow"):
				printerr("Check 6 failed on ",index," at ",game.pos," with ",game.contact," and ",game.track_count," track segments")
				quit(6)
				return
	print("Three pistes passed downhill, edging and pause checks.")
	quit()
