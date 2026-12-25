extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maç görüntüsü, topun sahadaki yerine göre sabit anlar. SHOT_DIR, TOD, Q, HAVA, DOK=1 dokunmatik, ANLAR=orta,uzak,...
const YER := {"orta": Vector3(0, 0, 4), "sol": Vector3(-14, 0, 7), "uzak": Vector3(10, 0, -28), "yakin": Vector3(-8, 0, 30), "ceza": Vector3(38, 0, 4), "kosede": Vector3(46, 0, 22), "tac": Vector3(-6, 0, 33.6), "yakinkose": Vector3(50, 0, 33.4), "ust": Vector3(4, 0, 33.6)}
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.demo = OS.get_environment("DEMO") == "1"
	gs.human_side = 0
	gs.camera_mode = 0
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 2
	gs.weather = int(OS.get_environment("HAVA"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	for i in 5:
		await physics_frame
	m.skip_intro()
	var dok := OS.get_environment("DOK") == "1"
	m.hud.touch_root.visible = dok
	for i in 420:
		await physics_frame
	var l := OS.get_environment("ANLAR").split(",") if OS.get_environment("ANLAR") != "" else PackedStringArray(YER.keys())
	for n in l:
		var hedef: Vector3 = YER[n]
		m.state = "play"
		var p = m.teams[0][9]
		if n in ["orta", "sol", "yakin"]:
			p = m.teams[0][6]
		p.position = hedef
		p.facing = PI / 2 * m.dir_of(0)
		p.vel = Vector3(m.dir_of(0) * 5.0, 0, 0)
		m.ball.position = hedef + Vector3(m.dir_of(0) * 0.6, 0.14, 0)
		m.ball.vel = p.vel
		m._gain(p)
		for i in 75:
			await physics_frame
		m.hud.touch_root.visible = dok
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
		print(n, " top ", m.ball.position, " durum ", m.state, " kam ", m.camera.position, " odak ", m.cam_focus)
	quit(0)
