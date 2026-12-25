extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): kısa tanıtım/denetim filmi (--write-movie ile). BOLUM=mac|toren|gol|yagmur, TOD, Q, SURE (kare), DOK=1 (dokunmatik tuşlar), YER=ceza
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
	if b == "korner":
		# korner: nişan (insan), orta, sonra bilgisayar oynar
		m.skip_intro()
		m.hud.touch_root.visible = false
		for i in 260:
			await physics_frame
		for z in [1.0, -1.0]:
			m.human_team = 0
			m.state = "play"
			m._begin_restart("corner", 0, Vector3(m.opp_goal(0).x - m.dir_of(0) * 0.3, 0, z * (m.HZ - 0.3)))
			for i in 150:
				m.hud.touch_stick = Vector2(0.45 * sin(i * 0.06), 0.35 * cos(i * 0.05)) if i > 30 else Vector2.ZERO
				await physics_frame
			m.hud.touch_stick = Vector2.ZERO
			Input.action_press("lob")
			await physics_frame
			await physics_frame
			Input.action_release("lob")
			m.human_team = -1
			for i in 330:
				await physics_frame
				if m.state in ["goal", "replay"] and i > 200:
					break
	elif b == "mac":
		# bilgisayar oynar; ekranda insan oynuyormuş gibi işaretler (yalnız görüntü: fizik adımından önce geri alınır)
		m.skip_intro()
		m.hud.touch_root.visible = OS.get_environment("DOK") == "1"
		var sec: Footballer = null
		var n := int(OS.get_environment("SURE")) if OS.get_environment("SURE") != "" else 480
		for i in n:
			await physics_frame
			m.controlled = null
			await process_frame
			if m.holder != null and m.holder.team == 0 and m.holder.role != "GK":
				sec = m.holder
			elif sec == null or (m.holder != null and m.holder.team == 1 and i % 40 == 0):
				var bd := INF
				for p in m.teams[0]:
					if p.role != "GK" and p.position.distance_to(m.ball.position) < bd:
						bd = p.position.distance_to(m.ball.position)
						sec = p
			for p in m.teams[0]:
				pass
			m.controlled = sec
			m.hud._update_tag(m, sec)
			m.hud.touch_root.visible = OS.get_environment("DOK") == "1"
			m.hud.touch_root.modulate.a = 0.75
	elif b == "toren":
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
