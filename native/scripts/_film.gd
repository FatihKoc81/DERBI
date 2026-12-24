extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): kısa tanıtım/denetim filmi (--write-movie ile). BOLUM=toren|gol|yagmur, TOD, Q
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var b := OS.get_environment("BOLUM")
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.auto_quality = false
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.time_of_day = int(OS.get_environment("TOD"))
	gs.weather = 1 if b == "yagmur" else 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	if b == "toren":
		while m.state == "intro":
			await physics_frame
	else:
		m.skip_intro()
		for i in (330 if b == "gol" else 720):
			await physics_frame
		if b == "gol":
			m.state = "play"
			var p = m.teams[0][9]
			var d: float = m.dir_of(0)
			p.position = Vector3(d * 34.0, 0, 8)
			p.facing = PI / 2 * d
			m.ball.position = p.position + Vector3(d * 0.4, 0.14, 0)
			m.ball.vel = Vector3.ZERO
			m._gain(p)
			for i in 30:
				await physics_frame
			var g = m.keeper_of(1)
			g.position = Vector3(d * 52.0, 0, 2.6)
			g.stun = 3.0
			m._shoot(p, 0.7, Vector3(0, 0, -0.8), true, 1.0)
			for i in 1300:
				await physics_frame
				if m.state == "restart" and i > 200:
					break
	quit(0)
