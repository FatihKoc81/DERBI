extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): ıslak zemin sıçraması yakından. SHOT_DIR, TOD, Q
func _initialize() -> void:
	call_deferred("_run")
func _snap(n: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/" + n + ".png")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.weather = 1
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.time_of_day = int(OS.get_environment("TOD"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	m.skip_intro()
	for i in 200:
		await physics_frame
	await _snap("yayin")
	m.holder = null
	m.kick_lock = 9.0
	for p in m.players:
		p.touch_cd = 9.0
	m.ball.position = Vector3(-6, 0.14, 6)
	m.ball.vel = Vector3(9, 5.5, 0)
	for i in 200:
		await physics_frame
		if m.su.toplam > 0 and m.ball.position.x > -2 and m.ball.vel.y > 1.0:
			break
	for i in 4:
		await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.camera.look_at_from_position(m.ball.position + Vector3(0.6, 0.9, 5.5), m.ball.position + Vector3(-0.4, 0.2, 0))
	m.camera.fov = 26
	await _snap("sekme")
	m.set_physics_process(true)
	m.set_process(true)
	m.kick_lock = 9.0
	var p = m.teams[0][6]
	p.position = Vector3(0, 0, 4)
	p.vel = Vector3(7, 0, 0)
	p.facing = PI / 2
	p.play("slide")
	for i in 17:
		await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.camera.look_at_from_position(p.position + Vector3(2.0, 1.3, 6.5), p.position + Vector3(0.3, 0.4, 0))
	m.camera.fov = 30
	await _snap("kayma")
	quit(0)
