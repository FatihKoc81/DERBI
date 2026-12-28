extends SceneTree
## Görsel kontrol için demo maç, korner ve penaltı. Karar ve vuruşlar normal maç kodundan gelir.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.local_two = false
	gs.commentary_voice = false
	gs.quality = 2
	gs.time_of_day = 0
	gs.weather = 0
	gs.auto_quality = false
	gs.camera_mode = 0
	gs.match_kind = "friendly"
	seed(453)
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.rng.seed = 456

	print("READY ",OS.get_environment("SEGMENT"))
	var segment := OS.get_environment("SEGMENT")
	if segment == "lineup":
		m.state_t = 3.85
		for i in 130: await physics_frame
	elif segment == "start":
		m.skip_intro()
		for i in 382: await physics_frame
	else:
		m.skip_intro()
		for i in 4: await physics_frame
		if segment == "corner":
			m.game_time = 1110.0
			m._begin_restart("corner",0,Vector3(m.dir_of(0) * m.HX,0,m.HZ))
			for i in 360: await physics_frame
		else:
			m.game_time = 2360.0
			m._begin_restart("penalty",1,Vector3(m.dir_of(1) * (m.HX - 11.0),0,0))
			for i in 330: await physics_frame
	print("PLAYBACK ", segment, " ", m.state, " passes ",m.stats.passes, " shots ",m.stats.shots," score ",m.score)
	quit(0)
