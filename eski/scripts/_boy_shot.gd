extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): taç çizgisinden, tekrar uzaklığında koşan oyuncular (duruş, yüz, ışık). SHOT_DIR, TOD, Q, HAVA
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 2
	gs.weather = int(OS.get_environment("HAVA"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	m.skip_intro()
	for i in 360:
		await physics_frame
	for n in 4:
		for i in 47:
			await physics_frame
		m.set_physics_process(false)
		m.set_process(false)
		Stadium.yakin_goster(m.stadium_st, true)
		var b: Vector3 = m.ball.position
		var c: Camera3D = m.camera
		var p := c.transform
		var f := c.fov
		var uz := 9.0 if n % 2 == 0 else 15.0
		c.look_at_from_position(Vector3(b.x - 2.0, 1.6, b.z + uz), Vector3(b.x, 1.35, b.z))
		c.fov = 24.0
		m._cull_poses()
		for i in 4:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/b%d.png" % n)
		c.transform = p
		c.fov = f
		Stadium.yakin_goster(m.stadium_st, false)
		m.set_physics_process(true)
		m.set_process(true)
	quit(0)
