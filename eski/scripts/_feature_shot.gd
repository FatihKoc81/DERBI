extends SceneTree
## Geliştirme aracı: yeni oyun özelliklerinin ekran görüntüleri (dışa aktarılmaz).
func _initialize() -> void:
	call_deferred("_run")
func _snap(name: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/" + name + ".png")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 2
	gs.time_of_day = 2
	gs.demo = true
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 600:
		await physics_frame
		if m.state == "play" and m.state_t > 2.0:
			break
	m._begin_restart("free_kick", 0, Vector3(m.dir_of(0) * (m.HX - 21.0), 0, 6.0))
	for i in 50:
		await physics_frame
	await _snap("f_wall")
	var d: Footballer = m.teams[1][2]
	m._give_card(d, "yellow")
	for i in 20:
		await physics_frame
	await _snap("f_card")
	m._begin_restart("penalty", 0, Vector3.ZERO)
	for i in 70:
		await physics_frame
	await _snap("f_pen")
	m._start_shootout()
	for i in 900:
		await physics_frame
	await _snap("f_shootout")
	# yakın oyuncu + top
	m.set_physics_process(false)
	var cam: Camera3D = m.camera
	var b: Vector3 = m.ball.position
	cam.position = b + Vector3(1.2, 0.6, 1.6)
	cam.look_at(b, Vector3.UP)
	cam.fov = 35
	await _snap("f_ball")
	quit(0)
