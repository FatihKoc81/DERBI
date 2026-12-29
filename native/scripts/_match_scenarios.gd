extends SceneTree
## Sabit konumlar, gerçek giriş ve fizik. Aynı betik 3.41.1 ile de çalışır.
var failed := 0
var passed := 0
var m

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL: ", what)
		failed += 1
	else:
		passed += 1

func place(side: int) -> void:
	m.human_team = side
	m.state = "play"
	m.state_t = 3.0
	m.shot_live = false
	m.offside_flag = null
	m.haz.clear()
	m._line_frame = [-1,-1]
	m._path_frame = -1
	m.pass_target = null
	m.last_touch = null
	m.buffered = ""
	m.charging = ""
	m._clear_preview()
	m.holder = null
	m.ball.position = Vector3(0.0,Ball.R,0)
	m.ball.vel = Vector3.ZERO
	m.ball.spin = Vector3.ZERO
	m.ball.sifirla()
	m.camera.transform = Transform3D.IDENTITY
	for p in m.players:
		p.position = Vector3(-50*m.dir_of(p.team),0,31)
		p.anim = "run"
		p.touch_cd = 0.0
		p.stun = 0.0
		p.vel = Vector3.ZERO
		p.run_t = 0.0
		p.wants_ball = false
		p.facing = m.dir_of(p.team) * PI/2.0

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.local_two = false
	gs.quality = 0
	gs.commentary_voice = false
	gs.human_side = 0
	gs.match_kind = "friendly"
	seed(736)
	m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	m.rng.seed = 44
	var tiny := 0
	var one := 0
	var split := 0
	for side in 2:
		var p: Footballer = m.teams[side][6]
		var q: Footballer = m.teams[side][7]
		var r: Footballer = m.teams[side][8]
		var o: Footballer = m.teams[1-side][5]
		var d: Vector3 = Vector3.RIGHT * m.dir_of(side)
		for length in [1.5,1.9,2.4,2.9]:
			for angle in [-0.5,0.0,0.5]:
				place(side)
				var a := d.rotated(Vector3.UP,angle)
				p.position = Vector3.ZERO
				q.position = a * length
				r.position = d * 15.0
				m.holder = p
				m._set_controlled(p)
				m.ball.position = a * 0.45 + Vector3.UP * Ball.R
				var pick: Dictionary = m._choose_pass(p,a,"pass_ball",true,0.13)
				if pick.get("q") == q:
					m._pass_to(p,q,"pass_ball",0.13,pick.plan)
					for tick in 32:
						m._ball_update(1.0/60)
						if m.holder != null: break
					if m.holder == q: tiny += 1
		for z in [-1,1]:
			for a in ["pass_ball","through_ball","lob"]:
				place(side)
				m._set_controlled(p)
				p.position = Vector3.ZERO
				q.position = Vector3(0,0,z*10)
				r.position = d * 8
				m.last_touch = r
				m.pass_target = p
				m.pass_kind = "pass_ball"
				m.ball.position = d * 0.45 + Vector3.UP*Ball.R
				m.ball.vel = -d * 6.0
				m.recv_auto = false
				m.hud.touch_stick = Vector2(0,z)
				Input.action_press(a)
				await physics_frame
				m._human_update(1.0/60.0)
				Input.action_release(a)
				m.hud.touch_stick = Vector2.ZERO
				await physics_frame
				m._human_update(1.0/60.0)
				m._gain(p)
				for i in 13: m._haz_adim(1.0/60.0)
				if m.last_kicker == p and m.pass_target == q: one += 1
		for block in [false,true]:
			place(side)
			p.position = Vector3.ZERO
			q.position = d*5
			r.position = d*16
			if block: o.position = d*9
			m.holder = p
			m._set_controlled(p)
			m.ball.position = d*0.42 + Vector3.UP*Ball.R
			m._pass_to(p,r,"pass_ball",0.88)
			for frame in 155:
				m._ball_update(1.0/60)
				if m.holder != null: break
			if m.holder == (o if block else r): split += 1
	check(tiny==24,"short reception")
	check(one==12,"queued direction")
	check(split==4,"pass beyond team-mate with live opponent")
	print("SCENARIOS short=", tiny, "/24 one-touch=",one,"/12 lane=",split,"/4")
	for side in 2:
		for corner in [-1,1]:
			place(side)
			var flag := Vector3(m.dir_of(side)*m.HX,0,corner*m.HZ)
			m._begin_restart("corner",side,flag)
			var dist: float = m.dist2d(m.ball.position,flag)
			check(dist>0.25 and dist<1.0,"corner flag clearance")
			m._restart_go()
			check(m.dist2d(m.ball.position,flag) > 0.2, "corner kick clearance")
	print("SCENARIO CHECKS ",passed," passed ",failed," failed")
	m.queue_free()
	await process_frame
	for i in 12:
		OS.delay_msec(16)
		await process_frame
	quit(1 if failed else 0)
