extends SceneTree
## Test 90. Alıcı seçiminden bağımsız olarak gerçek Ball.step ile uçuşu da karşılaştırır.
var errors := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(cond: bool, name: String) -> void:
	checks += 1
	if not cond:
		printerr("FAIL: ", name)
		errors += 1

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 0
	gs.demo = false
	gs.human_side = 0
	gs.local_two = false
	gs.commentary_voice = false
	gs.match_kind = "friendly"
	seed(4321)
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	m.rng.seed = 234
	m.state = "play"
	m.state_t = 4.0
	var p: Footballer = m.teams[0][6]
	var near: Footballer = m.teams[0][7]
	var far: Footballer = m.teams[0][9]
	for q in m.players:
		q.position = Vector3(-45, 0, 30) if q.team == 0 else Vector3(50, 0, 31)
		q.vel = Vector3.ZERO
	p.position = Vector3.ZERO
	p.facing = PI / 2
	near.position = Vector3(9,0,0)
	far.position = Vector3(27,0,0)
	m.holder = p
	m._set_controlled(p)
	m.ball.position = Vector3(0.4, Ball.R, 0)
	m._line_frame = [-1,-1]
	check(m._choose_pass(p, Vector3.RIGHT, "pass_ball", true, 0.1).get("q") == near, "short tap")
	check(m._choose_pass(p, Vector3.RIGHT, "pass_ball", true, 1.0).get("q") == far, "long press")
	far.position.z = 3.0
	var aim := far.position.normalized()
	check(m._choose_pass(p, aim, "pass_ball", true, 0.2).get("q") == far, "different channel")
	m.preview_owner = p
	m.pass_aim = aim
	m.pass_aim_time = 0.07
	m.charging = "pass_ball"
	m.charge = 0.15
	m._pass_preview(p, Vector3.ZERO, 0.02)
	check(m.preview_receiver == far, "early stick release")
	m._human_pass("pass_ball")
	check(m.pass_target == far and m.preview_owner == null, "preview matches actual pass")
	m.charging = ""
	m._gain(far)
	check(m.stats.completed[0] == 1 and m.stats.passes[0] == 1, "count one pass")
	check(m._pass_summary(0).contains("%100"), "half time success")
	# Real ball-step while the release lock is still active: a short ground pass
	# can be received, and the same release lock must not immunize it against defenders.
	var completed_before: int = m.stats.completed[0]
	var defender: Footballer = m.teams[1][4]
	for q in m.players:
		q.stun = 0.0
		q.anim = "run"
		q.touch_cd = 0.0
		q.vel = Vector3.ZERO
		q.position = Vector3(-45,0,30) if q.team == 0 else Vector3(50,0,31)
	p.position = Vector3.ZERO
	near.position = Vector3(1.5,0,0)
	m.holder = null
	m.last_touch = p
	m.last_kicker = p
	m.pass_target = near
	m.pass_kind = "pass_ball"
	m.offside_flag = null
	m.shot_live = false
	m.kick_lock = 0.25
	m.ball.tut = 0.0
	m.ball.hop = 0.0
	m.ball.position = Vector3(0.5,Ball.R,0)
	m.ball.vel = Vector3(9,0,0)
	m.ball.spin = Vector3.ZERO
	m._ball_update(1.0/60.0)
	check(m.holder == near and m.kick_lock > 0.0 and m.stats.completed[0] == completed_before + 1, "short pass collected during kicker cooldown")
	near.position = Vector3(8,0,0)
	defender.position = Vector3(1.1,0,0)
	m.holder = null
	m.last_touch = p
	m.last_kicker = p
	m.pass_target = near
	m.pass_kind = "pass_ball"
	m.kick_lock = 0.25
	m.ball.tut = 0.0
	m.ball.hop = 0.0
	m.ball.position = Vector3(0.5,Ball.R,0)
	m.ball.vel = Vector3(9,0,0)
	m.ball.spin = Vector3.ZERO
	m._ball_update(1.0/60.0)
	check(m.holder == defender and m.kick_lock > 0.0 and m.stats.completed[0] == completed_before + 1, "opponent can intercept live short pass")
	defender.position = Vector3(50,0,31)
	m.state = "play"
	near.position = Vector3(34,0,-3)
	p.position = Vector3(35,0,3)
	far.position = Vector3(30,0,9)
	m.teams[1][2].position = Vector3(36,0,-2)
	m.teams[1][3].position = Vector3(37,0,2)
	m._assign_marks(far, m.teams[1][6], m.teams[1][7], 1.0)
	check(m.marking.size() == 2 and m.marking.values().has(near) and m.marking.values().has(p), "unique marks")
	m.half = 2
	m.game_time = 5200.0
	m.score = [1,0]
	check(m.tac(1,"baski") > 0.6 and m.tac(1,"hat") > 0.5, "trailing CPU")
	m.score = [0,1]
	check(m.tac(1,"baski") < 0.0 and m.tac(1,"hat") < 0.0, "leading CPU")
	m.holder = null
	var peak := 0.0
	var shots := 0
	for wet in [false, true]:
		Ball.wet = wet
		for side in 2:
			var k: Footballer = m.keeper_of(side)
			var d: float = -m.dir_of(side)
			k.position = Vector3(d * 51.0, 0.0, 0.0)
			for curve in [-16.0,0.0,16.0]:
				for height in [0.14, 1.35]:
					m.ball.position = Vector3(d * 31.0, height, -0.65)
					m.ball.vel = Vector3(d * 26.0, -2.5 if height > 1.0 else 4.8, 1.4)
					m.ball.spin = Vector3(0,curve,0)
					var pred: Dictionary = m._shot_track(k)
					check(not pred.is_empty(), "flight crosses keeper")
					if pred.is_empty(): continue
					var dt := 1.0/60.0
					var prev: Vector3 = m.ball.position
					for j in 125:
						m.ball.step(dt)
						var cur: Vector3 = m.ball.position
						if d * (cur.x - k.position.x) >= 0:
							var u := (k.position.x - prev.x) / (cur.x - prev.x)
							var err: float = prev.lerp(cur,u).distance_to(pred.meet)
							peak = maxf(peak,err)
							check(err < 0.025, "trajectory error")
							shots += 1
							break
						prev = cur
	check(shots == 24, "shot coverage")
	print("KEEPER ", shots, " shots, max error (m) ", peak)
	var keeper: Footballer = m.keeper_of(1)
	m.ball.position = keeper.position + Vector3.UP
	m.ball.vel = Vector3(9,0,0)
	check(m._keeper_handling(keeper), "safe catch")
	m.ball.vel = Vector3(33,0,0)
	check(not m._keeper_handling(keeper), "parry hard shot")
	p.position = keeper.position + Vector3(-4,0,2)
	near.position = Vector3.ZERO
	far.position = Vector3.ZERO
	check(m._parry_direction(keeper) < 0.0, "parry away from attacker")
	m.hud.touch_root.visible = true
	m.hud.cine(true)
	check(not m.hud.touch_root.visible and not m.hud.radar.visible and not m.hud.kunye.visible, "clean breaks")
	m.state = "halftime"
	m.state_t = 3.0
	m.dokun()
	check(m.dokunuldu, "touch to continue")
	m.state = "play"
	m.shot_live = true
	m.shot_by = p
	m.attack_dir = [1.0,-1.0]
	m.ball.position = Vector3(38.0,0.12,8.0)
	m._record_shot(p)
	m._mark_shot(0,"save")
	m._mark_shot(0,"goal")
	check(m.shot_map.size() == 1 and m.shot_map[0].outcome == "save", "count a shot only once")
	m.ball.position = -m.ball.position
	m.attack_dir = [-1.0,1.0]
	m._record_shot(p)
	m._mark_shot(0,"goal")
	check(m.shot_map[1].x == m.shot_map[0].x and m.shot_map[1].z == m.shot_map[0].z and m.shot_map[1].x < 0,"halves are aligned")
	m.shootout = true
	m._record_shot(p)
	check(m.shot_map.size() == 2 and m.stats.shots[0] == 2,"shootout is separate")
	m.queue_free()
	# Hızlandırılmış fizik gerçek zamandan önce biter. Ses iş parçacığına kapanma süresi ver.
	await process_frame
	for tick in 10:
		OS.delay_msec(16)
		await process_frame
	if errors == 0: print("MATCH 90 OK ", checks, " checks")
	quit(1 if errors > 0 else 0)
