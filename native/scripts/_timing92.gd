extends SceneTree
var m
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, title: String) -> void:
	if ok: passed += 1
	else:
		printerr("FAIL: ", title)
		failed += 1

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.human_side = 0
	gs.quality = 0
	gs.local_two = false
	gs.demo = false
	gs.commentary_voice = false
	m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	m.rng.seed = 721
	m.state = "play"
	m.state_t = 4
	m.hud.touch_root.visible = true
	m.camera.transform = Transform3D.IDENTITY
	var dt := 1.0/60.0
	for side in 2:
		m.human_team = side
		var d: float = m.dir_of(side)
		var p: Footballer = m.teams[side][3]
		var q: Footballer = m.teams[side][8]
		var keeper: Footballer = m.keeper_of(1-side)
		for o in m.players:
			o.stun = 0
			o.anim = "run"
			o.vel = Vector3.ZERO
			o.position = Vector3(-50*m.dir_of(o.team),0,29)
		m.ball.position = Vector3(0.45*d,Ball.R,0)
		m.ball.sifirla()
		p.position = Vector3.ZERO
		p.facing = PI * 0.5 * d
		q.position = Vector3(8*d,0,0)
		m.holder = p
		m._set_controlled(p)
		m.hud.touch_stick = Vector2(d,0)
		m.hud._attacking = true
		m.hud._touch_down(4,3)
		m.hud._touch_down(5,1)
		await physics_frame
		m._human_update(dt)
		m.hud._touch_up(5)
		await physics_frame
		m._human_update(dt)
		m.hud._touch_up(4)
		m.hud.touch_stick = Vector2.ZERO
		check(m.pass_target == q and p.run_t > 2.0 and p.run_goal.x*d > 5, "sprint + pass requests overlap")
		var timer: float = p.run_t
		m._ai_update(dt)
		check(p.run_t < timer and d*p.vel.x>0, "pasör beklemeden koşuyor")
		p.position.x = 17.0*d
		p.vel = Vector3(7*d,0,0)
		var goal: Vector3 = m._timed_run(p,Vector3(29*d,0,3),19.0)
		check(goal.x*d < 18.5 and goal.x*d > 15.5, "reserve stopping distance")
		keeper.position = Vector3(51*d,0,0)
		keeper.facing = -d*PI*0.5
		keeper.vel = Vector3.ZERO
		m.pass_kind = "through_ball"
		m.pass_target = q
		m.last_touch = p
		m.last_kicker = p
		m.holder = null
		q.position = Vector3(34*d,0,4)
		q.vel = Vector3(3*d,0,0)
		m.ball.position = Vector3(37*d,Ball.R,0)
		m.ball.vel = Vector3(12*d,0,0)
		m.ball.sifirla()
		m._path_frame = -1
		var meet: Vector3 = m._sweep_point(keeper)
		check(meet!=Vector3.INF and m._in_own_box(keeper,meet) and meet.x*d<51, "through ball reachable in box")
		q.position = Vector3(46*d,0,0)
		check(m._sweep_point(keeper) == Vector3.INF, "avoid a late sweep")
		q.position = Vector3(39*d,0,2)
		m.holder = q
		m.ball.position = q.position + Vector3(0.4*d,Ball.R,0)
		m.ball.vel = Vector3(6*d,0,0)
		q.iste = Vector3(6*d,0,0)
		var clean: Dictionary = m._first_touch(q,q.forward())
		m.ball.vel = Vector3(-18*d,0,0)
		var hard: Dictionary = m._first_touch(q,q.forward())
		check(clean.delay < hard.delay and hard.velocity.is_finite(), "arrival speed and angle")
		m._box.clear()
		q.space_owner = p
		q.space_rank = 0
		q.space_pt = Vector3(-40*d,0,-28)
		q.space_t = 0.35
		q.run_t = 0.0
		q.run_cd = 8.0
		m.holder = p
		var t: Vector3 = m._support_run(q,Vector3(27*d,0,8),-1,dt)
		check(q.space_rank == -1 and q.space_pt.length() < 8 and t.is_finite(), "position cache role change")
	m.holder = null
	m.pass_target = null
	m.ball.vel = Vector3.ZERO
	m.cam_mode = 0
	m.pen_active = false
	m.state = "play"
	for x in [-53.8,-42.0,-14.0,0.0,14.0,42.0,53.8]:
		for z in [-34.9,-23.0,0.0,23.0,34.9]:
			m.ball.position = Vector3(x,Ball.R,z)
			m.cam_cut = true
			m._camera(dt)
			var eyes: Vector3 = m.camera.to_local(m.ball.position)
			var half := -eyes.z*tan(deg_to_rad(m.camera.fov*0.5))
			check(eyes.z<0 and absf(eyes.y)<0.92*half and absf(eyes.x)<0.95*half*16.0/9.0, "broadcast framing %s" % m.ball.position)
	print("TIMING CHECKS ",passed," passed ",failed," failed")
	m.queue_free()
	await process_frame
	for frame in 12:
		OS.delay_msec(16)
		await process_frame
	quit(0 if failed == 0 else 1)
