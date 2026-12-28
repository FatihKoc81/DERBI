extends SceneTree
## Görsel denetim. Gerçek maç sahnesini çalıştır, yalnız seçilen kareleri çiz.
func _initialize() -> void:
	call_deferred("_run")

func _shot(label: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var file := OS.get_environment("SHOT_DIR") + "/" + label + ".png"
	if img == null or img.save_png(file) != OK:
		push_error("Görüntü kaydedilemedi " + label)
		quit(1)
	print("CAPTURE ", label, " ", img.get_size())
	RenderingServer.render_loop_enabled = false

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.commentary_voice = false
	gs.human_side = 0
	gs.quality = int(OS.get_environment("Q"))
	gs.time_of_day = int(OS.get_environment("TOD"))
	gs.weather = int(OS.get_environment("RAIN"))
	gs.auto_quality = false
	gs.camera_mode = 0
	seed(234)
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.rng.seed = 11
	RenderingServer.render_loop_enabled = false
	for i in 5: await physics_frame
	m.skip_intro()
	for i in 160: await physics_frame
	m.hud.touch_root.visible = OS.get_environment("DOK") == "1"
	m.hud._dokun_t = 0.0
	await _shot("kickoff")
	m.state = "play"
	m.state_t = 1.0
	m.game_time = 1245.0
	m.hud.banner_t = 0.01
	m.hud.say_t = 0.01
	var p = m.teams[0][6]
	m.ball.position = p.position + Vector3(0.4, 0.14, 0)
	m._gain(p)
	Input.action_press("move_right")
	for i in 170: await physics_frame
	Input.action_release("move_right")
	m.hud._dokun_t = 0.0
	if m.holder and m.holder.team == 0:
		Input.action_press("pass_ball")
	for i in 12: await physics_frame
	await _shot("play")
	Input.action_release("pass_ball")
	for i in 120: await physics_frame
	await _shot("transition")
	m._begin_restart("corner", 0, Vector3(m.dir_of(0) * m.HX, 0, m.HZ))
	for i in 45: await physics_frame
	await _shot("corner")
	m.state = "play"
	m._end_half()
	for i in 50: await physics_frame
	await _shot("half")
	RenderingServer.render_loop_enabled = true
	quit(0)
