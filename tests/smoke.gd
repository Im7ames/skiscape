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
			quit(1)
			return
		game.touch_keys["Right"] = true
		for tick in range(90):
			game._physics_process(1.0/120)
		if game.heading <= 0 or game.velocity.x <= 0:
			quit(2)
			return
		game.pause_run()
		if game.running:
			quit(3)
			return
	print("Three pistes passed downhill, edging and pause checks.")
	quit()
