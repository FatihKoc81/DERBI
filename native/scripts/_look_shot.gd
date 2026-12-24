extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): 3.31 görünüm denetimi. PART=line (tören ve yakın yüzler), play (yayın kamerası), goal (gol, sevinç, tekrar),
## skill (çalım yakın çekim). SHOT_DIR, TOD, Q
func _initialize() -> void:
	call_deferred("_run")
var dir := ""
func _snap(n: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
func _run() -> void:
	var gs = root.get_node("GameState")
	dir = OS.get_environment("SHOT_DIR")
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.demo = true
	gs.camera_mode = 0
	gs.home_team = int(OS.get_environment("HOME_T"))
	gs.away_team = int(OS.get_environment("AWAY_T")) if OS.get_environment("AWAY_T") != "" else 1
	gs.time_of_day = int(OS.get_environment("TOD"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	var part := OS.get_environment("PART")
	if part == "line":
		for i in 6:
			await process_frame
		m.state_t = 4.6
		for i in 30:
			await physics_frame
		await _snap("sira1")
		m.state_t = 6.6
		for i in 20:
			await physics_frame
		await _snap("sira2")
		m.set_physics_process(false)
		m.set_process(false)
		for k in 4:
			var p = m.teams[k % 2][[9, 4, 6, 1][k]]
			var f: Vector3 = p.forward()
			m.camera.look_at_from_position(p.position + f * 1.5 + f.cross(Vector3.UP) * 0.45 + Vector3(0, 1.62, 0), p.position + Vector3(0, 1.52, 0))
			m.camera.fov = 26
			for i in 3:
				await process_frame
			await _snap("yakin%d" % k)
	else:
		m.skip_intro()
		if part == "play":
			for k in 4:
				for i in 170:
					await physics_frame
				await _snap("yayin%d" % k)
		elif part == "goal":
			for i in 200:
				await physics_frame
			m.state = "play"
			m.last_touch = m.teams[0][9]
			m.teams[0][9].position = Vector3(m.dir_of(0) * 44.0, 0, 4)
			m.ball.position = Vector3(m.dir_of(0) * (m.HX + 0.5), 0.5, 0.5)
			m._goal(0)
			for k in 4:
				for i in 45:
					await physics_frame
				await _snap("gol%d" % k)
		elif part == "skill":
			for i in 60:
				await physics_frame
			for mv in m.SKILL_MOVES:
				pass
	quit(0)
