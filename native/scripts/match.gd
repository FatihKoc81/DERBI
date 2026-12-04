extends Node3D
## DERBİ maç motoru: takım taktiği, top sürme, pas/şut/orta, kaleci, kurallar, tekrar, kamera.

const HX := 54.0
const HZ := 35.0
const GOAL_W := 3.66
const GOAL_H := 2.44
const HALF_GAME := 2700.0      # oyun saniyesi (45 dk)

signal finished(result: Dictionary)

var GS: Node
var players: Array[Footballer] = []
var teams := [[], []]          # Array[Footballer] her takım
var team_data := [{}, {}]
var attack_dir := [1.0, -1.0]
var ball: Ball
var camera: Camera3D
var hud: MatchHud
var sfx: Sfx
var crowd_mat: ShaderMaterial

var state := "kickoff"          # kickoff, play, restart, goal, replay, halftime, fulltime
var state_t := 0.0
var half := 1
var game_time := 0.0
var time_rate := 1.0
var score := [0, 0]
var stats := {"shots": [0, 0], "on_target": [0, 0], "passes": [0, 0], "poss": [0.0, 0.0], "fouls": [0, 0], "corners": [0, 0]}
var scorers: Array = []

var holder: Footballer = null
var referee: Footballer
var last_touch: Footballer = null
var last_kicker: Footballer = null
var kick_lock := 0.0
var pass_target: Footballer = null
var offside_flag: Footballer = null
var shot_live := false
var shot_team := -1
var keeper_plan := {}
var keeper_hold := 0.0

var human_team := 0
var controlled: Footballer = null
var switch_cd := 0.0
var charge := 0.0
var charging := ""
var pressing := false

var restart_kind := ""
var restart_team := 0
var restart_taker: Footballer = null
var restart_pos := Vector3.ZERO
var kickoff_team := 0

var replay_buf: Array = []
var replay_i := 0.0
var rec_t := 0.0
var cam_focus := Vector3.ZERO
var cam_vel := Vector3.ZERO
var cam_lead := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_mode := 0
var celebrate_player: Footballer = null
var commentary_cd := 0.0
var diff := {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	GS = get_node("/root/GameState")
	rng.randomize()
	human_team = -1 if GS.demo else 0
	cam_mode = GS.camera_mode
	var d: int = GS.difficulty
	diff = {
		"react": [0.55, 0.38, 0.24, 0.14][d],
		"speed": [0.88, 0.96, 1.02, 1.07][d],
		"pass_err": [0.16, 0.09, 0.05, 0.025][d],
		"shot_err": [1.7, 1.15, 0.8, 0.55][d],
		"tackle": [0.3, 0.45, 0.58, 0.7][d],
		"keeper": [0.55, 0.72, 0.84, 0.92][d],
	}
	time_rate = HALF_GAME / (GS.match_seconds() * 0.5)
	var th: Dictionary = Teams.get_team(GS.home_team)
	var ta: Dictionary = Teams.get_team(GS.away_team)
	Stadium.fan_colors = [th.shirt, th.trim, ta.shirt]
	Stadium.night = GS.night
	var built := Stadium.build(self, GS.quality)
	Stadium.fan_colors = []
	crowd_mat = built.crowd
	team_data[0] = Teams.get_team(GS.home_team)
	team_data[1] = Teams.get_team(GS.away_team)
	if GS.home_team == GS.away_team:
		team_data[1] = team_data[1].duplicate()
		var t: Dictionary = team_data[1]
		t.shirt = t.trim
		t.trim = Color(0.1, 0.1, 0.1) if t.shirt.v > 0.6 else Color(0.95, 0.95, 0.95)
	_spawn_teams()
	ball = Ball.new()
	add_child(ball)
	sfx = Sfx.new()
	add_child(sfx)
	camera = Camera3D.new()
	camera.fov = 40
	camera.far = 400
	camera.current = true
	add_child(camera)
	hud = MatchHud.new()
	hud.match_node = self
	add_child(hud)
	hud.setup(team_data[0], team_data[1])
	kickoff_team = 0
	_kickoff(0)
	cam_focus = Vector3.ZERO
	camera.position = Vector3(0, 20, 45)
	hud.say("%s - %s  •  Maç başlıyor!" % [team_data[0].name, team_data[1].name])
	state = "intro"
	state_t = 0.0
	hud.intro_banner(team_data[0], team_data[1])
	sfx.set_excitement(0.7)

func _keeper_kit(team: int) -> Dictionary:
	var c := Color(0.15, 0.75, 0.25) if team == 0 else Color(0.95, 0.85, 0.15)
	return {"shirt": c, "trim": Color(0.05, 0.05, 0.05), "shorts": c.darkened(0.4), "socks": c}

func _spawn_teams() -> void:
	for t in 2:
		var sq := Teams.squad(GS.home_team if t == 0 else GS.away_team)
		for i in 11:
			var p := Footballer.new()
			add_child(p)
			p.setup(t, i, sq[i], team_data[t], _keeper_kit(t))
			p.name = "T%d_%d" % [t, i]
			players.append(p)
			teams[t].append(p)
	# Hakem (oyuna karışmaz, topu çapraz izler)
	referee = Footballer.new()
	add_child(referee)
	referee.setup(2, 0, {"role": "REF", "name": "Hakem", "number": 0, "stats": {}, "slot": Vector2.ZERO, "skin": 1, "hair": 4},
		{"shirt": Color(0.78, 0.98, 0.12), "trim": Color(0.05, 0.05, 0.05), "shorts": Color(0.05, 0.05, 0.06), "socks": Color(0.05, 0.05, 0.06)}, {})
	referee.name = "Hakem"
	referee.position = Vector3(-6, 0, 10)

# ---------------------------------------------------------------- yardımcılar
func dir_of(team: int) -> float:
	return attack_dir[team]

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func dist2d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func opp_goal(team: int) -> Vector3:
	return Vector3(HX * dir_of(team), 0, 0)

func own_goal(team: int) -> Vector3:
	return Vector3(-HX * dir_of(team), 0, 0)

func rel_x(team: int, x: float) -> float:
	return x * dir_of(team)

func keeper_of(team: int) -> Footballer:
	return teams[team][0]

func is_human(p: Footballer) -> bool:
	return p != null and p == controlled

func ai_factor(p: Footballer) -> float:
	return 1.0 if p.team == human_team else float(diff.speed)

func max_speed(p: Footballer, sprint: bool) -> float:
	var base := 6.4 + p.stat("pace") * 2.0
	var s := base * (1.0 + 0.32 * p.stamina) if sprint else base * 0.82
	if p == holder:
		s *= 0.9
	return s * ai_factor(p)

# ---------------------------------------------------------------- yerleşim
func formation_pos(p: Footballer, kickoff := false) -> Vector3:
	var d := dir_of(p.team)
	var sx := p.slot.x
	var sz := p.slot.y
	if kickoff:
		return Vector3(sx * d, 0, sz * d)
	var bx := rel_x(p.team, ball.position.x)
	var poss := holder != null and holder.team == p.team
	var opp_poss := holder != null and holder.team != p.team
	var shift := clampf(bx * 0.6 + (16.0 if poss else (-4.0 if opp_poss else 4.0)), -10.0, 42.0)
	var factor: float = {"GK": 0.0, "DEF": 0.82, "MID": 1.0, "FWD": 1.0}[p.role]
	var tx: float = sx + shift * factor
	if p.role == "DEF":
		tx = clampf(tx, -48.0, 22.0 if poss else 6.0)
	elif p.role == "FWD":
		tx = clampf(tx, -20.0, 46.0)
	var width := 1.08 if poss else 0.78
	var tz := sz * width + ball.position.z * d * 0.22
	tz = clampf(tz, -HZ + 2.5, HZ - 2.5)
	# Kendi takım savunma çizgisine göre ofsayt sınırı: forvetler son defansın gerisinde bekler.
	if p.role == "FWD" and poss:
		var line := second_last_defender_x(1 - p.team)
		tx = minf(tx, maxf(line - 0.8, bx))
	return Vector3(tx * d, 0, tz * d)

func second_last_defender_x(def_team: int) -> float:
	## Savunan takımın sondan ikinci oyuncusunun hücum eden takım açısından rel_x değeri.
	var att := 1 - def_team
	var xs: Array = []
	for q in teams[def_team]:
		xs.append(rel_x(att, q.position.x))
	xs.sort()
	return float(xs[xs.size() - 2])

func _place_for_kickoff(team_kicking: int) -> void:
	for p in players:
		var pos := formation_pos(p, true)
		var d := dir_of(p.team)
		pos.x = minf(pos.x * d, -1.0) * d
		if p.team != team_kicking and pos.length() < 10.0:
			pos = pos.normalized() * 10.0
		p.position = pos
		p.vel = Vector3.ZERO
		p.facing = atan2(d, 0.0)
		p.anim = "run"
		p.stun = 0.0
	var fwd: Footballer = teams[team_kicking][10]
	var mate: Footballer = teams[team_kicking][9]
	var d2 := dir_of(team_kicking)
	fwd.position = Vector3(-0.6 * d2, 0, 0.2)
	mate.position = Vector3(-1.0 * d2, 0, -4.0)
	restart_taker = fwd

func _kickoff(team: int) -> void:
	kickoff_team = team
	holder = null
	ball.vel = Vector3.ZERO
	ball.spin = Vector3.ZERO
	ball.position = Vector3(0, Ball.R, 0)
	_place_for_kickoff(team)
	_begin_restart("kickoff", team, Vector3(0, Ball.R, 0), restart_taker)

# ---------------------------------------------------------------- duran toplar
func _begin_restart(kind: String, team: int, pos: Vector3, taker: Footballer = null) -> void:
	state = "restart"
	state_t = 0.0
	restart_kind = kind
	restart_team = team
	restart_pos = pos
	holder = null
	pass_target = null
	offside_flag = null
	shot_live = false
	keeper_plan.clear()
	ball.position = Vector3(pos.x, Ball.R, pos.z)
	ball.vel = Vector3.ZERO
	ball.spin = Vector3.ZERO
	if taker == null:
		if kind == "goal_kick":
			taker = keeper_of(team)
		else:
			var best := INF
			for p in teams[team]:
				if p.role == "GK" and kind != "free_kick":
					continue
				var dd: float = dist2d(p.position, pos)
				if dd < best:
					best = dd
					taker = p
	if kind == "penalty":
		var best_shot := -1.0
		for p in teams[team]:
			if p.stat("shooting") > best_shot:
				best_shot = p.stat("shooting")
				taker = p
	restart_taker = taker
	var toward := (opp_goal(team) - pos).normalized() if kind != "throw_in" else Vector3(0, 0, -signf(pos.z))
	if kind == "corner":
		toward = (Vector3(opp_goal(team).x * 0.85, 0, 0) - pos).normalized()
	taker.position = pos - toward * (0.55 if kind != "throw_in" else 0.3)
	taker.facing = atan2(toward.x, toward.z)
	taker.vel = Vector3.ZERO
	var opp := 1 - team
	var keep := 9.15 if kind in ["corner", "free_kick", "goal_kick", "kickoff"] else 2.5
	if kind == "penalty":
		_place_penalty(team, taker)
	else:
		for p in teams[opp]:
			var dd: float = dist2d(p.position, pos)
			if dd < keep and p.role != "GK":
				var away := flat(p.position - pos)
				if away.length() < 0.1:
					away = -toward
				p.position = pos + away.normalized() * keep
				p.position.x = clampf(p.position.x, -HX + 0.5, HX - 0.5)
				p.position.z = clampf(p.position.z, -HZ + 0.5, HZ - 0.5)
		if kind == "corner":
			_place_corner(team)
		if kind == "goal_kick":
			for p in teams[opp]:
				if absf(p.position.x - pos.x) < 17.0 and absf(p.position.z) < 21.0:
					p.position.x = pos.x + 18.0 * dir_of(team)
	if human_team == team:
		_set_controlled(taker)
	elif human_team >= 0 and controlled != null:
		_auto_switch(true)
	var names := {"kickoff": "Santra", "throw_in": "Taç atışı", "corner": "Korner", "goal_kick": "Kale vuruşu", "free_kick": "Serbest vuruş", "penalty": "PENALTI!"}
	if kind != "kickoff":
		hud.banner(names.get(kind, ""), 1.2)
	if kind == "corner":
		stats.corners[team] += 1

func _place_corner(team: int) -> void:
	var g := opp_goal(team)
	var spots := [Vector3(-6, 0, -3), Vector3(-8, 0, 3), Vector3(-11, 0, 0), Vector3(-4, 0, 1.5), Vector3(-14, 0, -6)]
	var att: Array = []
	for p in teams[team]:
		if p.role != "GK" and p != restart_taker:
			att.append(p)
	att.sort_custom(func(a, b): return a.stat("shooting") > b.stat("shooting"))
	for i in mini(spots.size(), att.size()):
		var s: Vector3 = spots[i]
		att[i].position = Vector3(g.x - dir_of(team) * absf(s.x), 0, s.z)
	var defs: Array = teams[1 - team].duplicate()
	for i in range(1, defs.size()):
		if i - 1 < att.size() and i <= 6:
			defs[i].position = att[i - 1].position + Vector3(dir_of(team) * 0.9, 0, 0.5)

func _place_penalty(team: int, taker: Footballer) -> void:
	var g := opp_goal(team)
	var spot := Vector3(g.x - dir_of(team) * 11.0, Ball.R, 0)
	restart_pos = spot
	ball.position = spot
	taker.position = spot - Vector3(dir_of(team) * 1.2, 0, 0)
	taker.facing = atan2(dir_of(team), 0)
	var gk := keeper_of(1 - team)
	gk.position = Vector3(g.x - dir_of(team) * 0.3, 0, 0)
	gk.facing = atan2(-dir_of(team), 0)
	var i := 0
	for p in players:
		if p == taker or p == gk:
			continue
		p.position = Vector3(g.x - dir_of(team) * (19.0 + (i % 3) * 1.5), 0, -14.0 + i * 1.5)
		p.vel = Vector3.ZERO
		i += 1

func _restart_update(delta: float) -> void:
	var taker := restart_taker
	ball.position = Vector3(restart_pos.x, Ball.R if restart_kind != "throw_in" else 1.9, restart_pos.z)
	if restart_kind == "throw_in":
		ball.position = taker.position + taker.forward() * 0.1 + Vector3(0, 2.0, 0)
	ball.vel = Vector3.ZERO
	var wait := 0.7 if restart_kind != "penalty" else 1.6
	if state_t < wait:
		return
	if taker.team == human_team:
		var stick := _stick()
		if stick.length() > 0.2:
			taker.turn_toward(stick, 3.0, delta)
		var timeout := state_t > 12.0
		if restart_kind == "penalty":
			if Input.is_action_just_pressed("shoot") or timeout:
				charging = "shoot"
				charge = 0.0
			if charging == "shoot" and (Input.is_action_just_released("shoot") or timeout):
				_restart_go()
				_human_shoot(maxf(charge, 0.45))
				charging = ""
			elif charging == "shoot":
				charge = minf(charge + delta, 1.2)
			return
		var act := ""
		for a in ["pass_ball", "lob", "through_ball", "shoot"]:
			if Input.is_action_just_pressed(a):
				act = a
		if timeout:
			act = "pass_ball"
		if act == "":
			return
		_restart_go()
		if act == "shoot" and restart_kind == "free_kick" and dist2d(taker.position, opp_goal(taker.team)) < 32.0:
			_human_shoot(0.75)
		elif restart_kind == "corner" or (restart_kind == "throw_in" and act == "lob"):
			_cross(taker, _stick())
		else:
			_human_pass(act)
	else:
		if state_t < wait + 0.45:
			return
		_restart_go()
		var g := opp_goal(taker.team)
		match restart_kind:
			"penalty":
				_ai_shoot(taker, 0.7)
			"corner":
				_cross(taker, Vector3.ZERO)
			"goal_kick":
				_ai_long_ball(taker)
			"free_kick":
				if dist2d(taker.position, g) < 28.0 and rng.randf() < 0.65:
					_ai_shoot(taker, 0.75)
				else:
					_ai_pass(taker, true)
			_:
				_ai_pass(taker, true)

func _restart_go() -> void:
	var taker := restart_taker
	state = "play"
	state_t = 0.0
	holder = taker
	ball.position = taker.position + taker.forward() * 0.5 + Vector3(0, Ball.R, 0)
	if restart_kind == "throw_in":
		taker.play("throw")
		ball.position = taker.position + taker.forward() * 0.3 + Vector3(0, 2.0, 0)
	if restart_kind in ["kickoff", "penalty"]:
		sfx.play("whistle", -10.0)

# ---------------------------------------------------------------- giriş
func _stick() -> Vector3:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if hud and hud.touch_stick.length() > 0.08:
		v = hud.touch_stick
	return Vector3(v.x, 0, v.y)

func _set_controlled(p: Footballer) -> void:
	if human_team < 0 or p == null or p.team != human_team:
		return
	if controlled == p:
		return
	if controlled:
		controlled.set_controlled(false)
	controlled = p
	p.set_controlled(true)
	switch_cd = 0.35

func _auto_switch(force := false) -> void:
	if human_team < 0:
		return
	if not force and switch_cd > 0.0:
		return
	var target := ball.predict(0.4)
	var best: Footballer = null
	var bd := INF
	for p in teams[human_team]:
		if p.role == "GK" and dist2d(p.position, target) > 6.0:
			continue
		var dd: float = dist2d(p.position, target)
		# Kendi kalesine yakın oyunculara hafif öncelik (top ile kale arası)
		dd -= clampf(rel_x(human_team, target.x - p.position.x), -3.0, 3.0) * 0.4
		if dd < bd:
			bd = dd
			best = p
	if best and (controlled == null or dist2d(controlled.position, target) > bd + 3.5 or force):
		_set_controlled(best)

func _human_update(delta: float) -> void:
	if controlled == null:
		return
	var p := controlled
	switch_cd = maxf(0.0, switch_cd - delta)
	var stick := _stick()
	var sprint := Input.is_action_pressed("sprint") and p.stamina > 0.05
	if Input.is_action_just_pressed("switch_player"):
		_manual_switch(stick)
		p = controlled
	var have := holder == p
	# Savunmada A basılı: baskı (top sahibine koşar)
	pressing = not have and Input.is_action_pressed("pass_ball") and holder != null and holder.team != p.team
	var desire := stick
	if pressing:
		var tgt := holder.position + holder.vel * 0.25 - holder.forward() * 0.3
		desire = flat(tgt - p.position).normalized()
	elif desire.length() < 0.15 and not have:
		desire = Vector3.ZERO
	if p.busy():
		desire = Vector3.ZERO
	var spd := max_speed(p, sprint) * clampf(desire.length(), 0.0, 1.0)
	var target_v := desire.normalized() * spd if desire.length() > 0.05 else Vector3.ZERO
	_accel(p, target_v, delta, have)
	if p.stamina < 1.0 or sprint:
		p.stamina = clampf(p.stamina + (-0.07 if sprint and desire.length() > 0.3 else 0.03) * delta, 0.0, 1.0)
	# Eylemler
	if have:
		if Input.is_action_just_pressed("shoot"):
			charging = "shoot"; charge = 0.0
		elif Input.is_action_just_pressed("lob"):
			charging = "lob"; charge = 0.0
		elif Input.is_action_just_pressed("through_ball"):
			charging = "through_ball"; charge = 0.0
		elif Input.is_action_just_pressed("pass_ball"):
			charging = "pass_ball"; charge = 0.0
		if charging != "":
			charge = minf(charge + delta, 1.2)
			if Input.is_action_just_released(charging) or charge >= 1.2:
				match charging:
					"shoot": _human_shoot(charge)
					"lob":
						if absf(p.position.z) > 18.0 and rel_x(p.team, p.position.x) > 25.0:
							_cross(p, stick)
						else:
							_human_pass("lob")
					_: _human_pass(charging)
				charging = ""
	else:
		charging = ""
		var incoming := holder == null and (pass_target == p or (last_touch != null and last_touch.team == p.team and dist2d(ball.predict(0.6), p.position) < 4.0))
		if incoming:
			for a in ["pass_ball", "shoot", "through_ball", "lob"]:
				if Input.is_action_just_pressed(a):
					buffered = a
					buffered_t = 0.7
			buffered_t -= delta
			if buffered != "" and buffered_t > 0.0:
				return
		buffered = ""
		if Input.is_action_just_pressed("pass_ball"):
			_try_tackle(p, false)
		if Input.is_action_just_pressed("shoot"):
			_try_tackle(p, true)
		if Input.is_action_just_pressed("through_ball"):
			_call_second_press()
		if Input.is_action_just_pressed("lob") and ball.position.y > 1.0 and dist2d(p.position, ball.position) < 2.0:
			_header(p)

var second_press: Footballer = null
var buffered := ""
var buffered_t := 0.0
func _call_second_press() -> void:
	if holder == null:
		return
	var best: Footballer = null
	var bd := INF
	for q in teams[human_team]:
		if q == controlled or q.role == "GK":
			continue
		var dd: float = dist2d(q.position, holder.position)
		if dd < bd:
			bd = dd
			best = q
	second_press = best

func _manual_switch(stick: Vector3) -> void:
	var best: Footballer = null
	var bs := -INF
	for q in teams[human_team]:
		if q == controlled or (q.role == "GK" and dist2d(q.position, ball.position) > 12.0):
			continue
		var to := flat(q.position - ball.position)
		var sc: float = -to.length()
		if stick.length() > 0.3:
			sc = -to.length() * 0.4 + flat(q.position - controlled.position).normalized().dot(stick.normalized()) * 14.0
		if sc > bs:
			bs = sc
			best = q
	if best:
		if holder == controlled:
			pass
		else:
			_set_controlled(best)
			switch_cd = 0.6

func _human_pass(kind: String) -> void:
	var p := controlled
	var stick := _stick()
	var aim := stick.normalized() if stick.length() > 0.3 else p.forward()
	var target := _best_pass_target(p, aim, kind == "through_ball", stick.length() > 0.3)
	if target == null:
		var pw := 10.0 + charge * 14.0
		_kick(p, aim * pw + Vector3.UP * (pw * 0.35 if kind == "lob" else 0.5), "pass")
		return
	_pass_to(p, target, kind, charge)

func _best_pass_target(p: Footballer, aim: Vector3, through: bool, strict: bool) -> Footballer:
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p:
			continue
		var to := flat(q.position - p.position)
		var dd: float = to.length()
		if dd < 3.0 or dd > 55.0:
			continue
		var al := to.normalized().dot(aim)
		if strict and al < 0.55:
			continue
		var sc: float = al * 3.0 - dd * 0.025 + _lane_safety(p.position, q.position, 1 - p.team) * 0.5
		if through:
			sc += clampf(rel_x(p.team, q.position.x - p.position.x), -5.0, 20.0) * 0.04
		if q.role == "GK":
			sc -= 1.5
		if sc > bs:
			bs = sc
			best = q
	return best

func _lane_safety(a: Vector3, b: Vector3, opp: int) -> float:
	var ab := flat(b - a)
	var L := ab.length()
	var worst := 6.0
	for o in teams[opp]:
		var ao := flat(o.position - a)
		var t := clampf(ao.dot(ab) / maxf(L * L, 0.01), 0.0, 1.0)
		var d := (ao - ab * t).length()
		worst = minf(worst, d / (0.5 + t * 1.4))
	return clampf(worst, 0.0, 6.0)

func _human_shoot(ch: float) -> void:
	var p := controlled
	var stick := _stick()
	var finesse := Input.is_action_pressed("finesse")
	_shoot(p, clampf(ch / 1.0, 0.15, 1.2), stick, finesse, 1.0)

# ---------------------------------------------------------------- vuruşlar
func _kick(p: Footballer, v: Vector3, kind: String, spin := Vector3.ZERO) -> void:
	holder = null
	last_touch = p
	last_kicker = p
	kick_lock = 0.28
	ball.vel = v
	ball.spin = spin
	ball.position.y = maxf(ball.position.y, Ball.R + 0.01)
	if p.anim != "throw":
		p.play("kick", 1.0)
	p.touch_cd = 0.3
	sfx.play("kick", -2.0 if v.length() > 20.0 else -7.0, rng.randf_range(0.9, 1.1))
	if kind != "shot":
		shot_live = false

func _pass_to(p: Footballer, q: Footballer, kind: String, ch: float) -> void:
	var lead := 0.45 if kind != "through_ball" else 1.05
	var tgt := q.position + q.vel * lead
	if kind == "through_ball":
		tgt += Vector3(dir_of(p.team), 0, 0) * (4.0 + ch * 7.0)
	tgt.x = clampf(tgt.x, -HX + 1.0, HX - 1.0)
	tgt.z = clampf(tgt.z, -HZ + 1.0, HZ - 1.0)
	var acc_err: float = (1.05 - p.stat("passing")) * 0.6 + (0.0 if p.team == human_team else float(diff.pass_err))
	var to := flat(tgt - ball.position)
	var d := to.length()
	to = to.rotated(Vector3.UP, rng.randf_range(-1, 1) * acc_err * 0.25)
	var v: Vector3
	if kind == "lob":
		var ang := deg_to_rad(32.0 + clampf(d, 0, 50) * 0.2)
		var sp := sqrt(9.81 * d / sin(2.0 * ang)) * (1.04 + d * 0.0016)
		v = to.normalized() * sp * cos(ang) + Vector3.UP * sp * sin(ang)
	else:
		var end_speed := 6.5 if kind == "pass_ball" else 8.0
		var sp := sqrt(end_speed * end_speed + 2.0 * (2.4 + 0.1 * 12.0) * d) * 0.98
		sp = clampf(sp, 8.0, 27.0)
		v = to.normalized() * sp + Vector3.UP * 0.6
	stats.passes[p.team] += 1
	pass_target = q
	offside_flag = _check_offside(p, q)
	_kick(p, v, "pass")
	if p.team == human_team:
		_set_controlled(q)

func _check_offside(passer: Footballer, q: Footballer) -> Footballer:
	if state == "restart" and restart_kind in ["throw_in", "corner", "goal_kick"]:
		return null
	var rx := rel_x(q.team, q.position.x)
	if rx <= 0.0:
		return null
	if rx <= rel_x(q.team, ball.position.x):
		return null
	if rx > second_last_defender_x(1 - q.team) + 0.4:
		return q
	return null

func _cross(p: Footballer, stick: Vector3) -> void:
	var g := opp_goal(p.team)
	var box_target := Vector3(g.x - dir_of(p.team) * rng.randf_range(6.0, 11.0), 0, rng.randf_range(-4.0, 4.0))
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p or q.role == "GK":
			continue
		var in_box := absf(q.position.x - g.x) < 17.0 and absf(q.position.z) < 18.0
		var sc: float = (8.0 if in_box else 0.0) - dist2d(q.position, box_target) * 0.3 + q.stat("shooting") * 2.0
		if stick.length() > 0.3:
			sc += flat(q.position - p.position).normalized().dot(stick.normalized()) * 4.0
		if sc > bs:
			bs = sc
			best = q
	if best:
		pass_target = best
		box_target = best.position + best.vel * 0.9
	var to := flat(box_target - ball.position)
	var d := to.length()
	var ang := deg_to_rad(24.0)
	var sp := sqrt(9.81 * d / sin(2.0 * ang)) * (1.05 + d * 0.0018)
	var v := to.normalized() * sp * cos(ang) + Vector3.UP * sp * sin(ang)
	var curl := Vector3.UP * (-signf(to.cross(Vector3.UP).dot(Vector3(dir_of(p.team), 0, 0))) * 3.5)
	stats.passes[p.team] += 1
	_kick(p, v, "cross", curl * 0.0)
	if p.team == human_team and best:
		_set_controlled(best)
	commentary("Ceza sahasına orta!")

func _shoot(p: Footballer, power: float, stick: Vector3, finesse: bool, human_mul: float) -> void:
	var g := opp_goal(p.team)
	var d: float = dist2d(p.position, g)
	var aim_z: float
	if stick.length() > 0.3:
		aim_z = clampf(stick.z * dir_of(p.team) * 1.0, -1.0, 1.0) * 2.9 * dir_of(p.team)
		aim_z = clampf(stick.z * 3.0, -2.9, 2.9)
	else:
		aim_z = -signf(p.position.z + rng.randf_range(-0.5, 0.5)) * 2.3
	var pw := clampf(power, 0.15, 1.2)
	var speed := lerpf(14.0, 29.0, minf(pw, 1.0)) * (0.82 if finesse else 1.0)
	var err: float = (1.1 - p.stat("shooting")) * 2.4 + d * 0.028 + maxf(0.0, pw - 0.95) * 4.0
	if p.team != human_team:
		err *= float(diff.shot_err)
	if finesse:
		err *= 0.7
	var pressure := _nearest_opp_dist(p)
	if pressure < 2.0:
		err *= 1.4
	var aim_y := lerpf(0.4, 2.1, clampf(pw * 0.9, 0.0, 1.0)) + maxf(0.0, pw - 1.0) * 3.0
	var tgt := Vector3(g.x, aim_y, aim_z + rng.randf_range(-1, 1) * err)
	tgt.y += rng.randf_range(-0.6, 0.8) * err * 0.5
	var flat_to := flat(tgt - ball.position)
	var t := flat_to.length() / speed
	var vy := (tgt.y - ball.position.y + 0.5 * 9.81 * t * t) / t
	var v := flat_to.normalized() * speed + Vector3.UP * clampf(vy, 0.2, 14.0)
	var spin := Vector3.ZERO
	if finesse:
		spin = Vector3.UP * signf(aim_z - p.position.z) * -6.0 * dir_of(p.team)
	stats.shots[p.team] += 1
	if absf(tgt.z) < GOAL_W and tgt.y < GOAL_H:
		stats.on_target[p.team] += 1
	shot_live = true
	shot_team = p.team
	pass_target = null
	offside_flag = null
	keeper_plan.clear()
	_kick(p, v, "shot", spin)
	sfx.set_excitement(0.75)
	commentary(["Şut!", "Kaleyi yokluyor!", "Sert vurdu!", "Plase denedi!" if finesse else "Füze gibi!"][rng.randi() % 4])

func _ai_shoot(p: Footballer, power: float) -> void:
	var aim := Vector3(0, 0, rng.randf_range(-1, 1))
	_shoot(p, power + rng.randf_range(-0.1, 0.15), aim, rng.randf() < 0.35, 1.0)

func _ai_pass(p: Footballer, safe: bool) -> void:
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p:
			continue
		var dd: float = dist2d(p.position, q.position)
		if dd < 4.0 or dd > 40.0:
			continue
		var prog := rel_x(p.team, q.position.x - p.position.x)
		var sc: float = _lane_safety(p.position, q.position, 1 - p.team) * 0.9 + clampf(prog, -15, 25) * (0.05 if safe else 0.1) - dd * 0.02
		if q.role == "GK":
			sc -= 2.0
		if sc > bs:
			bs = sc
			best = q
	if best:
		_pass_to(p, best, "pass_ball" if dist2d(p.position, best.position) < 28 else "lob", 0.4)
	else:
		_kick(p, p.forward() * 14.0 + Vector3.UP * 4.0, "pass")

func _ai_long_ball(p: Footballer) -> void:
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p:
			continue
		var sc: float = rel_x(p.team, q.position.x) * 0.05 + _lane_safety(p.position, q.position, 1 - p.team) * 0.4 - absf(dist2d(p.position, q.position) - 35.0) * 0.05
		if sc > bs:
			bs = sc
			best = q
	_pass_to(p, best, "lob" if dist2d(p.position, best.position) > 22 else "pass_ball", 0.6)

func _header(p: Footballer) -> void:
	var g := opp_goal(p.team)
	var in_box := absf(p.position.x - g.x) < 17.0 and absf(p.position.z) < 18.0
	p.play("header")
	if in_box:
		var tgt := Vector3(g.x, rng.randf_range(0.3, 2.2), rng.randf_range(-3.2, 3.2))
		var v := (tgt - ball.position).normalized() * rng.randf_range(12.0, 18.0)
		stats.shots[p.team] += 1
		if absf(tgt.z) < GOAL_W:
			stats.on_target[p.team] += 1
		shot_live = true
		shot_team = p.team
		keeper_plan.clear()
		_kick(p, v, "shot")
		commentary("Kafa vuruşu!")
	else:
		var fwd := Vector3(dir_of(p.team), 0, -p.position.z * 0.02).normalized()
		_kick(p, fwd * 14.0 + Vector3.UP * 5.0, "pass")
	p.anim = "header"

# ---------------------------------------------------------------- top kapma / müdahale
func _try_tackle(p: Footballer, slide: bool) -> void:
	if p.busy() or p.tackle_cd > 0.0:
		return
	p.tackle_cd = 0.6 if not slide else 1.2
	if slide:
		p.play("slide")
		p.vel = p.forward() * 9.5
		return
	if holder == null or holder.team == p.team or holder.role == "GK" and keeper_hold > 0.0:
		return
	if dist2d(p.position, holder.position) > 1.9:
		return
	var front := flat(p.position - holder.position).normalized().dot(holder.forward())
	var chance := 0.28 + (p.stat("defending") - holder.stat("passing") * 0.6 - 0.2) + front * 0.12
	if p.team != human_team:
		chance += float(diff.tackle) - 0.45
	p.play("kick", 1.0)
	if rng.randf() < chance:
		var loser := holder
		if rng.randf() < 0.55:
			_gain(p)
		else:
			holder = null
			ball.vel = flat(p.position - loser.position).normalized().rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * rng.randf_range(5.0, 8.0)
			last_touch = p
		loser.stun = 0.45
		sfx.play("soft", -8)
	else:
		p.stun = 0.4
		if front < -0.4 and rng.randf() < 0.25:
			_foul(p, holder)

func _slide_contact(p: Footballer) -> void:
	if p.anim != "slide" or p.anim_t > 0.55:
		return
	var foot := p.position + p.forward() * 0.9
	if holder != null and holder.team != p.team and holder.role != "GK":
		var victim := holder
		var ball_d := dist2d(foot, ball.position)
		var body_d := dist2d(foot, victim.position)
		if ball_d < 1.15:
			holder = null
			last_touch = p
			ball.vel = p.forward() * rng.randf_range(7.0, 11.0) + Vector3.UP * 0.5
			victim.stun = 0.6
			if body_d < 0.9 and rng.randf() < 0.35:
				victim.play("fall")
			p.anim_t = 0.56
			sfx.play("soft", -6)
		elif body_d < 1.0:
			p.anim_t = 0.56
			_foul(p, victim)
	elif holder == null and dist2d(foot, ball.position) < 1.0 and ball.position.y < 0.6:
		last_touch = p
		ball.vel = p.forward() * 9.0 + Vector3.UP * 0.4
		p.anim_t = 0.56

func _foul(offender: Footballer, victim: Footballer) -> void:
	victim.play("fall")
	stats.fouls[offender.team] += 1
	sfx.play("whistle", -6)
	var pos := victim.position
	pos.x = clampf(pos.x, -HX + 1, HX - 1)
	pos.z = clampf(pos.z, -HZ + 1, HZ - 1)
	var g := own_goal(offender.team)
	var in_box := absf(pos.x - g.x) < 16.5 and absf(pos.z) < 20.16
	var card := ""
	if rng.randf() < 0.22:
		card = "  •  SARI KART: %s" % offender.pname
	hud.banner("FAUL!" + card, 1.6)
	commentary("Hakem düdüğü çaldı, faul.")
	await get_tree().create_timer(0.9).timeout
	if state != "play":
		return
	if in_box:
		_begin_restart("penalty", victim.team, pos)
	else:
		_begin_restart("free_kick", victim.team, pos)

func _gain(p: Footballer) -> void:
	if offside_flag != null and p == offside_flag:
		var pos := p.position
		offside_flag = null
		hud.banner("OFSAYT", 1.3)
		sfx.play("whistle", -6)
		commentary("Yan hakem bayrağı kaldırdı: ofsayt.")
		_begin_restart("free_kick", 1 - p.team, pos)
		return
	offside_flag = null
	if holder != null and holder.team != p.team:
		holder.stun = maxf(holder.stun, 0.3)
	holder = p
	last_touch = p
	pass_target = null
	shot_live = false
	if p.team == human_team:
		_set_controlled(p)
		if buffered != "" and buffered_t > 0.0 and p.role != "GK":
			var act := buffered
			buffered = ""
			charge = 0.45
			if act == "shoot":
				_human_shoot(0.7)
			elif act == "lob" and absf(p.position.z) > 18.0 and rel_x(p.team, p.position.x) > 25.0:
				_cross(p, _stick())
			else:
				_human_pass(act)
			commentary("Tek dokunuş!")
			return
	if p.role == "GK" and _in_own_box(p, ball.position):
		keeper_hold = 1.6

func _in_own_box(p: Footballer, pos: Vector3) -> bool:
	var g := own_goal(p.team)
	return absf(pos.x - g.x) < 16.5 and absf(pos.z) < 20.16

func _nearest_opp_dist(p: Footballer) -> float:
	var best := INF
	for o in teams[1 - p.team]:
		best = minf(best, dist2d(o.position, p.position))
	return best

# ---------------------------------------------------------------- yapay zekâ
func _interceptor(team: int) -> Footballer:
	var best: Footballer = null
	var bt := INF
	for p in teams[team]:
		if p.role == "GK" and not _in_own_box(p, ball.position):
			continue
		var sp := max_speed(p, true)
		for k in range(0, 16):
			var t := k * 0.15
			var bp := ball.predict(t) if k > 0 else ball.position
			if bp.y > 2.4:
				continue
			var need := maxf(0.0, dist2d(p.position, bp) - 0.6) / sp + 0.15
			if need <= t or k == 15:
				var total := maxf(need, t)
				if total < bt:
					bt = total
					best = p
				break
	return best

func _ai_update(delta: float) -> void:
	var chasers := [null, null]
	var pressers := [null, null]
	var covers := [null, null]
	if holder == null:
		chasers[0] = _interceptor(0)
		chasers[1] = _interceptor(1)
	else:
		var def := 1 - holder.team
		var arr: Array = teams[def].duplicate()
		arr.sort_custom(func(a, b): return dist2d(a.position, holder.position) < dist2d(b.position, holder.position))
		var k := 0
		for q in arr:
			if q.role == "GK":
				continue
			if k == 0:
				pressers[def] = q
			elif k == 1:
				covers[def] = q
				break
			k += 1
	if human_team >= 0 and holder == null and chasers[human_team] != null and controlled != chasers[human_team]:
		if last_touch == null or last_touch.team != human_team or pass_target == null:
			_auto_switch()
	elif human_team >= 0 and holder != null and holder.team != human_team:
		_auto_switch()
	for p in players:
		if p == controlled:
			continue
		if p.role == "GK" and p.anim == "dive":
			_keeper_ai(p, delta)
			continue
		if p.busy():
			p.vel = p.vel.move_toward(Vector3.ZERO, 10.0 * delta) if p.anim != "slide" else p.vel.move_toward(Vector3.ZERO, 11.0 * delta)
			continue
		if p.role == "GK":
			_keeper_ai(p, delta)
			continue
		if p == holder:
			_carrier_ai(p, delta)
			continue
		var target := formation_pos(p)
		var sprint := false
		if holder == null and p == chasers[p.team]:
			var t := clampf(dist2d(p.position, ball.position) / max_speed(p, true), 0.0, 2.0)
			target = ball.predict(t)
			sprint = true
		elif holder == null and pass_target == p:
			target = ball.predict(0.5)
			sprint = true
		elif holder != null and holder.team != p.team:
			if p == pressers[p.team] or p == second_press:
				var g := own_goal(p.team)
				target = holder.position + holder.vel * 0.3 + flat(g - holder.position).normalized() * 1.1
				sprint = dist2d(p.position, holder.position) > 7.0
				if not sprint and dist2d(p.position, holder.position) < 4.0:
					target = p.position.lerp(target, 0.6)
				if dist2d(p.position, holder.position) < 1.6 and p.tackle_cd <= 0.0 and rng.randf() < delta / float(diff.react if p.team != human_team else 0.4) * 0.22:
					if rng.randf() < 0.08 and not _in_own_box(p, holder.position):
						p.facing = atan2(holder.position.x - p.position.x, holder.position.z - p.position.z)
						_try_tackle(p, true)
					else:
						_try_tackle(p, false)
			elif p == covers[p.team]:
				var g2 := own_goal(p.team)
				target = holder.position.lerp(g2, 0.25)
			else:
				# Adam adama: en yakın rakip hücumcuyu goal-side kapat
				var mark := _nearest_attacker(p)
				if mark and dist2d(mark.position, own_goal(p.team)) < 40.0:
					target = target.lerp(mark.position.lerp(own_goal(p.team), 0.15), 0.4)
		elif holder != null and holder.team == p.team:
			target = _support_run(p, target)
			sprint = dist2d(p.position, target) > 8.0
		if p.team == human_team and second_press == p and (holder == null or holder.team == human_team):
			second_press = null
		_move_to(p, target, sprint, delta)

func _nearest_attacker(p: Footballer) -> Footballer:
	var best: Footballer = null
	var bd := 14.0
	for o in teams[1 - p.team]:
		if o.role == "GK":
			continue
		var dd: float = dist2d(o.position, p.position)
		if dd < bd:
			bd = dd
			best = o
	return best

func _support_run(p: Footballer, base: Vector3) -> Vector3:
	var d := dir_of(p.team)
	var t := base
	var bx := rel_x(p.team, holder.position.x)
	if p.role == "FWD":
		var line := second_last_defender_x(1 - p.team)
		var phase := sin(Time.get_ticks_msec() * 0.0007 + p.index * 1.7)
		var rx := clampf(line - 0.6 + (phase * 4.0 if phase < 0 else 0.0), bx - 4.0, 50.0)
		t.x = rx * d
		if phase > 0.6 and rel_x(p.team, p.position.x) < line - 0.5:
			t.x = (line - 0.3) * d
	elif p.role == "MID":
		t.x = clampf(rel_x(p.team, t.x), bx - 12.0, bx + 10.0) * d
	# Kendini pas için aç: en yakın rakipten uzaklaş
	var o := _nearest_attacker(p)
	if o and dist2d(o.position, p.position) < 4.0:
		t += flat(p.position - o.position).normalized() * 3.0
	t.x = clampf(t.x, -HX + 1.5, HX - 1.5)
	t.z = clampf(t.z, -HZ + 1.5, HZ - 1.5)
	return t

func _carrier_ai(p: Footballer, delta: float) -> void:
	p.think_t -= delta
	var g := opp_goal(p.team)
	var d := dir_of(p.team)
	var dist_g := dist2d(p.position, g)
	var pressure := _nearest_opp_dist(p)
	var react: float = diff.react if p.team != human_team else 0.3
	# Sürüş yönü: kaleye doğru, rakiplerden kaçınarak
	var want := flat(g - p.position).normalized()
	if rel_x(p.team, p.position.x) < 20.0:
		want = Vector3(d, 0, -p.position.z * 0.01).normalized()
	for o in teams[1 - p.team]:
		var to := flat(o.position - p.position)
		var L := to.length()
		if L < 7.0 and to.normalized().dot(want) > -0.2:
			var side := to.cross(Vector3.UP).normalized()
			if side.dot(want) < 0.0:
				side = -side
			want += side * (7.0 - L) * 0.18 - to.normalized() * (7.0 - L) * 0.06
	want = want.normalized()
	if absf(p.position.z) > HZ - 3.0:
		want.z -= signf(p.position.z) * 0.6
	if absf(p.position.x) > HX - 3.0:
		want.x -= signf(p.position.x) * 0.6
	var space := true
	for o in teams[1 - p.team]:
		var to2 := flat(o.position - p.position)
		if to2.length() < 6.0 and to2.normalized().dot(want) > 0.5:
			space = false
	var sprint := (space or pressure > 3.5) and p.stamina > 0.25
	_accel(p, want.normalized() * max_speed(p, sprint), delta, true)
	p.stamina = clampf(p.stamina + (-0.05 if sprint else 0.03) * delta, 0.0, 1.0)
	if p.think_t > 0.0 or state != "play":
		return
	p.think_t = react + rng.randf_range(0.0, 0.25)
	var angle_ok := absf(p.position.z) < 17.0 or dist_g < 15.0
	if dist_g < 34.0 and angle_ok:
		var shoot_p := 0.16 + (34.0 - dist_g) * 0.05
		if _lane_safety(p.position, g, 1 - p.team) < 0.4:
			shoot_p *= 0.45
		if rng.randf() < shoot_p:
			_ai_shoot(p, clampf(0.5 + dist_g * 0.022, 0.55, 0.98))
			return
	if absf(p.position.z) > 20.0 and rel_x(p.team, p.position.x) > 30.0 and rng.randf() < 0.45:
		_cross(p, Vector3.ZERO)
		return
	var pass_chance := (0.07 if pressure > 4.5 else 0.22) + (0.5 if pressure < 2.2 else 0.0) + (0.1 if rel_x(p.team, p.position.x) < -10.0 else 0.0) - (0.1 if dist_g < 32.0 else 0.0)
	if rng.randf() < pass_chance:
		var best: Footballer = null
		var bs := 0.6 if pressure > 2.6 else -INF
		for q in teams[p.team]:
			if q == p or q.role == "GK":
				continue
			var dd: float = dist2d(p.position, q.position)
			if dd < 5.0 or dd > 38.0:
				continue
			var prog := rel_x(p.team, q.position.x - p.position.x)
			var sc: float = _lane_safety(p.position, q.position, 1 - p.team) * 0.7 + clampf(prog, -12.0, 28.0) * 0.06 - dd * 0.015
			if _nearest_opp_dist(q) < 2.0:
				sc -= 0.8
			if sc > bs:
				bs = sc
				best = q
		if best:
			var through := best.role == "FWD" and rng.randf() < 0.45 and rel_x(p.team, best.position.x) > 10.0
			var kind := "through_ball" if through else ("lob" if _lane_safety(p.position, best.position, 1 - p.team) < 0.8 and dist2d(p.position, best.position) > 18.0 else "pass_ball")
			_pass_to(p, best, kind, 0.4)

func _keeper_ai(k: Footballer, delta: float) -> void:
	var g := own_goal(k.team)
	var d := dir_of(k.team)
	if holder == k:
		keeper_hold -= delta
		_accel(k, Vector3.ZERO, delta, true)
		if keeper_hold <= 0.0 and k != controlled:
			if rng.randf() < 0.5:
				_ai_pass(k, true)
			else:
				_ai_long_ball(k)
		return
	# Şut tepkisi
	if shot_live and shot_team != k.team and not keeper_plan.has(k.team):
		var vx := ball.vel.x * -d
		if vx > 4.0:
			var t := (absf(g.x) - absf(ball.position.x)) / maxf(absf(ball.vel.x), 0.1)
			if t > 0.0 and t < 1.6:
				var pz := ball.position.z + ball.vel.z * t
				var py := ball.position.y + ball.vel.y * t - 4.9 * t * t
				var on_target := absf(pz) < GOAL_W + 0.2 and py < GOAL_H + 0.2 and py > -0.5
				var tk := clampf((k.position.x - ball.position.x) / ball.vel.x, 0.05, t)
				pz = ball.position.z + ball.vel.z * tk
				py = maxf(Ball.R, ball.position.y + ball.vel.y * tk - 4.9 * tk * tk)
				t = tk
				var skill := k.stat("keeping") * (float(diff.keeper) if k.team != human_team else 0.82)
				var reach := 1.1 + 2.7 * skill * clampf(t / 0.55, 0.25, 1.0)
				var dz := absf(pz - k.position.z)
				var speed := ball.vel.length()
				var save_p := clampf(skill * 1.3 - maxf(0.0, dz - 1.2) * 0.14 - maxf(0.0, speed - 22.0) * 0.02 - (0.12 if py > 1.9 and dz > 1.8 else 0.0), 0.08, 0.95)
				var will := on_target and dz <= reach and rng.randf() < save_p
				keeper_plan[k.team] = {"t": t, "z": pz, "y": py, "will": will, "on": on_target, "react": 0.12 + (1.0 - skill) * 0.2}
	var plan: Dictionary = keeper_plan.get(k.team, {})
	if not plan.is_empty():
		plan.react -= delta
		if absf(ball.vel.x) > 1.0:
			var tk2 := (k.position.x - ball.position.x) / ball.vel.x
			if tk2 > 0.0:
				var acc := ball.spin.cross(ball.vel) * 0.0105
				plan.z = ball.position.z + ball.vel.z * tk2 + 0.5 * acc.z * tk2 * tk2
				plan.t = tk2
				if k.anim == "dive":
					k.vel.z = clampf((float(plan.z) - k.position.z) / maxf(tk2, 0.12), -8.5, 8.5)
		if plan.react <= 0.0 and k.anim != "dive" and plan.on:
			var dz2: float = plan.z - k.position.z
			if absf(dz2) > 0.9 or plan.y > 1.7:
				var side := signf(dz2) * -d
				k.play("dive", signf(dz2) * d if absf(dz2) > 0.9 else 0.0)
				k.anim_side = signf(dz2) * (1.0 if d > 0 else -1.0)
				k.vel = Vector3(0, 0, clampf(dz2 / maxf(plan.t, 0.25), -8.5, 8.5))
				side = side
			plan.react = 99.0
		if k.anim == "dive" and k.anim_t > 0.7:
			k.vel = k.vel.move_toward(Vector3.ZERO, 6.0 * delta)
		var hand := k.position + Vector3(0, 1.0 if k.anim != "dive" else 0.6, 0)
		if k.anim != "dive":
			var lat := clampf(float(plan.z) - k.position.z, -1.0, 1.0)
			k.vel = k.vel.move_toward(Vector3(0, 0, lat * 6.0), 40.0 * delta)
		if plan.will and dist2d(hand, ball.position) < 1.7 and absf(ball.position.y - 1.0) < 1.9:
			_keeper_save(k, ball.vel.length() < 21.0 and rng.randf() < 0.55)
		return
	# Konumlanma
	var bp := ball.position
	var to_ball := flat(bp - g)
	var dist := to_ball.length()
	var out := clampf(dist * 0.1, 0.8, 6.5)
	var tgt := g + to_ball.normalized() * out
	tgt.z = clampf(tgt.z, -GOAL_W + 0.3, GOAL_W - 0.3)
	var sprint := false
	if holder == null and _in_own_box(k, bp) and bp.y < 2.6 and (ball.vel.length() < 14.0 or dist2d(k.position, bp) < 3.0):
		var nearest_att := INF
		for o in teams[1 - k.team]:
			nearest_att = minf(nearest_att, dist2d(o.position, bp))
		if dist2d(k.position, bp) < nearest_att + 1.5:
			tgt = bp
			sprint = true
	elif holder != null and holder.team != k.team and _in_own_box(k, holder.position) and dist2d(holder.position, g) < 11.0:
		tgt = holder.position.lerp(g, 0.35)
		sprint = true
	_move_to(k, tgt, sprint, delta, true)

func _keeper_save(k: Footballer, catch: bool) -> void:
	keeper_plan.clear()
	shot_live = false
	last_touch = k
	if catch:
		holder = k
		keeper_hold = 1.4
		ball.vel = Vector3.ZERO
		hud.banner("KALECİ YAKALADI", 1.0)
		commentary("Kaleci topu kontrol etti.")
	else:
		var d := dir_of(k.team)
		holder = null
		ball.vel = Vector3(d * rng.randf_range(4.0, 9.0), rng.randf_range(2.0, 5.0), signf(ball.position.z + 0.01) * rng.randf_range(3.0, 8.0))
		kick_lock = 0.35
		last_kicker = k
		hud.banner("MÜTHİŞ KURTARIŞ!", 1.2)
		commentary("Kaleci uzandı ve çeldi!")
	sfx.set_excitement(0.8)
	sfx.play("soft", -4)
	if k.team == human_team:
		_set_controlled(k)

func _move_to(p: Footballer, target: Vector3, sprint: bool, delta: float, keeper := false) -> void:
	var to := flat(target - p.position)
	var L := to.length()
	var v := Vector3.ZERO
	if L > 0.35:
		var sp := minf(max_speed(p, sprint), L * 2.2 + 0.6)
		v = to / L * sp
	_accel(p, v, delta, false)
	if not keeper and L < 1.2 and holder != null:
		p.turn_toward(flat(ball.position - p.position), 6.0, delta)
	p.stamina = clampf(p.stamina + (-0.05 if sprint else 0.035) * delta, 0.0, 1.0)

func _accel(p: Footballer, target_v: Vector3, delta: float, with_ball: bool) -> void:
	var a := 18.0 if target_v.length() > p.vel.length() else 22.0
	if with_ball:
		a *= 0.85
	p.vel = p.vel.move_toward(target_v, a * delta)
	if target_v.length() > 0.3:
		var rate := 9.0 if not with_ball else (6.5 if p.vel.length() < 7.0 else 4.6)
		p.turn_toward(target_v, rate, delta)
		# Dönüşte hız kaybı (ağırlık hissi)
		var align := p.forward().dot(target_v.normalized())
		if align < 0.3:
			p.vel *= 1.0 - (0.3 - align) * 2.0 * delta

# ---------------------------------------------------------------- top
func _ball_update(delta: float) -> void:
	kick_lock = maxf(0.0, kick_lock - delta)
	if holder != null:
		var p := holder
		if p.role == "GK" and keeper_hold > 0.0:
			ball.position = p.position + p.forward() * 0.35 + Vector3(0, 1.05, 0)
			ball.vel = p.vel
			ball.roll_visual(delta)
			return
		var spd := flat(p.vel).length()
		var run := clampf(spd / 8.0, 0.0, 1.3)
		# Her iki adımda bir dokunuş: top önde salınır, koşu hızlandıkça daha uzağa itilir.
		var touch := 0.5 + 0.5 * sin(p.phase * 0.5)
		var off := 0.45 + spd * 0.05 + touch * 0.32 * run
		var tgt := p.position + p.forward() * off + p.vel * 0.02
		tgt.y = Ball.R
		var k := 1.0 - exp(-(12.0 + 6.0 * (1.0 - run)) * delta)
		ball.position = ball.position.lerp(tgt, k)
		ball.vel = p.vel
		ball.roll_visual(delta)
		_steal_checks()
		return
	ball.step(delta)
	_frame_collisions()
	# Kapma
	if kick_lock > 0.0:
		return
	for p in players:
		if p.touch_cd > 0.0 or p.busy() and p.anim != "slide":
			continue
		if p == last_kicker and kick_lock > 0.0:
			continue
		var d: float = dist2d(p.position, ball.position)
		var reach := 0.75 if p.role != "GK" else (1.3 if _in_own_box(p, ball.position) else 0.75)
		var hmax := 1.0 if p.role != "GK" else (2.5 if _in_own_box(p, ball.position) else 1.0)
		if d < reach and ball.position.y < hmax:
			var sp := ball.vel.length()
			var ctrl := p.stat("passing") * 0.5 + 0.5
			if p.role == "GK" and _in_own_box(p, ball.position):
				if shot_live and shot_team != p.team:
					_keeper_save(p, sp < 20.0)
				else:
					_gain(p)
				return
			if sp < 13.0 + ctrl * 8.0 or p == pass_target or rng.randf() < ctrl * 0.4:
				_gain(p)
				sfx.play("soft", -14)
				return
			else:
				ball.vel = ball.vel * -0.25 + Vector3(rng.randf_range(-2, 2), 1.5, rng.randf_range(-2, 2))
				last_touch = p
				p.touch_cd = 0.4
				shot_live = false
				return
		elif d < 0.9 and ball.position.y >= 1.2 and ball.position.y < 2.5 and (p == pass_target or p.team != (last_touch.team if last_touch else -1)) and p.role != "GK":
			if p.team == human_team and p == controlled:
				_header(p)
			elif p.team != human_team or p != controlled:
				_header(p)
			p.touch_cd = 0.5
			return

func _steal_checks() -> void:
	# Hareket halindeki top sahibine çok yakın rakip omuz omuza mücadelede topu kapabilir.
	if holder == null or holder.role == "GK" and keeper_hold > 0.0:
		return
	for o in teams[1 - holder.team]:
		if o.busy() or o == controlled:
			continue
		var d: float = dist2d(o.position, ball.position)
		if d < 0.55 and rng.randf() < 0.006 * o.stat("defending") * (1.0 if o.team == human_team else float(diff.tackle) * 2.0):
			_gain(o)
			return

func _frame_collisions() -> void:
	var b := ball
	for sx in [-1.0, 1.0]:
		var x: float = sx * HX
		# Direkler
		for z in [-GOAL_W, GOAL_W]:
			var dx: float = b.position.x - x
			var dz: float = b.position.z - z
			var dd: float = sqrt(dx * dx + dz * dz)
			if dd < Ball.R + 0.06 and b.position.y < GOAL_H:
				var n := Vector3(dx, 0, dz) / maxf(dd, 0.001)
				b.vel = b.vel - n * (2.0 * b.vel.dot(n)) * 0.85
				b.position = Vector3(x, b.position.y, z) + n * (Ball.R + 0.07)
				b.position.y = b.position.y
				sfx.play("post", -2)
				commentary("Direkten döndü!")
				hud.banner("DİREK!", 0.9)
		# Üst direk
		var dx2: float = b.position.x - x
		var dy2 := b.position.y - GOAL_H
		var d2 := sqrt(dx2 * dx2 + dy2 * dy2)
		if d2 < Ball.R + 0.06 and absf(b.position.z) < GOAL_W:
			var n2 := Vector3(dx2, dy2, 0) / maxf(d2, 0.001)
			b.vel = b.vel - n2 * (2.0 * b.vel.dot(n2)) * 0.85
			b.position = Vector3(x, GOAL_H, b.position.z) + n2 * (Ball.R + 0.07)
			sfx.play("post", -2)
			hud.banner("ÜST DİREK!", 0.9)
		# File
		if absf(b.position.x) > HX and signf(b.position.x) == sx and absf(b.position.z) < GOAL_W and b.position.y < GOAL_H:
			var back := HX + 2.1
			if absf(b.position.x) > back:
				b.position.x = sx * back
				b.vel.x *= -0.15
				b.vel *= 0.35
				sfx.play("net", -4)
			if absf(b.position.z) > GOAL_W - Ball.R:
				b.vel.z *= -0.2
			if b.position.y > GOAL_H - Ball.R:
				b.vel.y = -absf(b.vel.y) * 0.2

func _rules() -> void:
	var b := ball.position
	if state != "play":
		return
	# Gol
	if absf(b.x) > HX + Ball.R and absf(b.z) < GOAL_W - Ball.R * 0.5 and b.y < GOAL_H - Ball.R * 0.5:
		var side := signf(b.x)
		var scoring_team := 0 if side == dir_of(0) else 1
		_goal(scoring_team)
		return
	if absf(b.z) > HZ + Ball.R:
		var team := 1 - (last_touch.team if last_touch else 0)
		_whistle_out("throw_in", team, Vector3(clampf(b.x, -HX + 0.5, HX - 0.5), 0, signf(b.z) * HZ))
		return
	if absf(b.x) > HX + Ball.R:
		var side2 := signf(b.x)
		var defending := 0 if side2 == -dir_of(0) else 1
		var lt := last_touch.team if last_touch else defending
		if lt == defending:
			_whistle_out("corner", 1 - defending, Vector3(side2 * (HX - 0.3), 0, signf(b.z) * (HZ - 0.3)))
		else:
			_whistle_out("goal_kick", defending, Vector3(side2 * (HX - 5.5), 0, signf(b.z) * 4.5))

func _whistle_out(kind: String, team: int, pos: Vector3) -> void:
	state = "out"
	state_t = 0.0
	holder = null
	shot_live = false
	set_meta("pending", [kind, team, pos])
	if kind == "corner":
		commentary("Korner kazandı %s." % team_data[team].short)

func _goal(team: int) -> void:
	state = "goal"
	state_t = 0.0
	score[team] += 1
	var scorer := last_touch
	var own := scorer != null and scorer.team != team
	var minute := int(game_time / 60.0) + 1
	var who := scorer.pname if scorer else "?"
	scorers.append({"team": team, "name": who + (" (k.k.)" if own else ""), "minute": minute})
	hud.goal_banner(team_data[team].short, who + (" (KK)" if own else ""), minute)
	hud.update_score()
	sfx.set_excitement(1.0)
	sfx.play("net", 0)
	celebrate_player = null if own else scorer
	if celebrate_player:
		celebrate_player.play("celebrate")
	commentary(["GOOOL! Muhteşem!", "Ağlar havalandı!", "Tribünler ayakta!"][rng.randi() % 3])
	kickoff_team = 1 - team

# ---------------------------------------------------------------- akış
func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	state_t += delta
	commentary_cd -= delta
	if state != "replay":
		_referee_update(delta)
	for p in players:
		p.name_lbl.visible = p.marker.visible or (p == holder and state == "play")
	match state:
		"intro":
			_idle_players(delta)
			if restart_taker:
				restart_taker.tick(delta)
			var k := clampf(state_t / 4.2, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			var a := lerpf(-2.3, -0.2, e)
			var r := lerpf(18.0, 40.0, e)
			camera.position = Vector3(sin(a) * r, lerpf(3.0, 15.5, e), cos(a) * r * 0.9 + 4.0)
			cam_look = Vector3(0, lerpf(1.2, 0.0, e), 0)
			camera.look_at(cam_look, Vector3.UP)
			camera.fov = 38.0
			var skip := state_t > 0.5 and (Input.is_action_just_pressed("pass_ball") or Input.is_action_just_pressed("pause"))
			if state_t > 4.4 or skip:
				hud.intro_banner({}, {})
				_begin_restart("kickoff", kickoff_team, Vector3(0, Ball.R, 0), teams[kickoff_team][10])
				cam_focus = Vector3.ZERO
			return
		"replay":
			_replay_step(delta)
			return
		"halftime", "fulltime":
			_idle_players(delta)
			_camera(delta)
			if state == "halftime" and state_t > 3.5:
				_second_half()
			return
		"out":
			_ai_update(delta)
			_move_all(delta)
			ball.step(delta)
			_camera(delta)
			if state_t > 0.85:
				var pend: Array = get_meta("pending")
				_begin_restart(pend[0], pend[1], pend[2])
			return
		"goal":
			Engine.time_scale = 0.45 if state_t < 1.0 else 1.0
			ball.step(delta)
			_frame_collisions()
			if celebrate_player:
				var corner := Vector3(dir_of(celebrate_player.team) * HX * 0.92, 0, signf(celebrate_player.position.z + 0.01) * HZ * 0.85)
				var to := flat(corner - celebrate_player.position)
				celebrate_player.vel = celebrate_player.vel.move_toward(to.normalized() * 6.0 if to.length() > 2.0 else Vector3.ZERO, 12.0 * delta)
				celebrate_player.turn_toward(celebrate_player.vel, 6.0, delta)
			_idle_players(delta, celebrate_player)
			_camera(delta)
			if state_t > 3.2:
				Engine.time_scale = 1.0
				_start_replay()
			return
	if state == "restart":
		_restart_update(delta)
		_idle_players(delta, restart_taker if restart_taker and restart_taker.team != human_team else null)
		if restart_taker:
			restart_taker.tick(delta)
		_camera(delta)
		hud.refresh(delta)
		return
	# Oyun
	game_time += delta * time_rate
	if holder:
		stats.poss[holder.team] += delta
	if human_team >= 0:
		_human_update(delta)
	_ai_update(delta)
	_move_all(delta)
	_ball_update(delta)
	_rules()
	_camera(delta)
	_record(delta)
	hud.refresh(delta)
	if crowd_mat:
		crowd_mat.set_shader_parameter("excite", sfx.excitement)
	var near_goal := absf(ball.position.x) > HX - 22.0
	sfx.set_excitement(maxf(sfx._target_ex, 0.45 if near_goal else 0.25))
	if game_time >= HALF_GAME * half and state == "play" and not (absf(ball.position.x) > HX - 18.0 and shot_live):
		_end_half()

func _move_all(delta: float) -> void:
	for p in players:
		if p.anim == "slide":
			_slide_contact(p)
		p.position += p.vel * delta
		p.position.y = 0.0
		p.position.x = clampf(p.position.x, -HX - 3.0, HX + 3.0)
		p.position.z = clampf(p.position.z, -HZ - 2.5, HZ + 2.5)
	# Basit ayrışma (oyuncular iç içe geçmesin)
	for i in players.size():
		var a := players[i]
		for j in range(i + 1, players.size()):
			var b := players[j]
			var dx := a.position.x - b.position.x
			var dz := a.position.z - b.position.z
			var d2 := dx * dx + dz * dz
			if d2 < 0.49 and d2 > 0.0001:
				var d := sqrt(d2)
				var push := (0.7 - d) * 0.5
				var n := Vector3(dx / d, 0, dz / d)
				a.position += n * push
				b.position -= n * push
	for p in players:
		p.tick(delta)

func _idle_players(delta: float, except: Footballer = null) -> void:
	for p in players:
		if p == except:
			p.position += p.vel * delta
			p.tick(delta)
			continue
		if state == "restart" and p != restart_taker:
			var tgt := formation_pos(p) if restart_kind in ["throw_in", "free_kick", "goal_kick"] else p.position
			if restart_kind in ["throw_in", "free_kick", "goal_kick"] and p.role != "GK":
				var to := flat(tgt - p.position)
				p.vel = p.vel.move_toward(to.normalized() * minf(to.length(), 5.0) if to.length() > 0.5 else Vector3.ZERO, 12.0 * delta)
				p.position += p.vel * delta
				p.turn_toward(p.vel if p.vel.length() > 0.5 else flat(ball.position - p.position), 5.0, delta)
				if p.team != restart_team and dist2d(p.position, ball.position) < 2.5:
					p.position = ball.position + flat(p.position - ball.position).normalized() * 2.5
				p.position.y = 0
				p.tick(delta)
				continue
			p.vel = Vector3.ZERO
			p.turn_toward(flat(ball.position - p.position), 4.0, delta)
		else:
			p.vel = p.vel.move_toward(Vector3.ZERO, 8.0 * delta)
			p.position += p.vel * delta
			p.position.y = 0
		if p != restart_taker:
			p.tick(delta)

func _end_half() -> void:
	sfx.play("whistle_long", -4)
	holder = null
	if half == 1:
		state = "halftime"
		state_t = 0.0
		hud.banner("İLK YARI SONA ERDİ", 3.0)
		commentary("İlk yarı bitti: %d - %d" % [score[0], score[1]])
	else:
		state = "fulltime"
		state_t = 0.0
		hud.banner("MAÇ SONA ERDİ", 3.0)
		var total: float = stats.poss[0] + stats.poss[1]
		var result := {"home": team_data[0].name, "away": team_data[1].name, "score": score.duplicate(), "scorers": scorers.duplicate(),
			"shots": stats.shots.duplicate(), "on_target": stats.on_target.duplicate(), "passes": stats.passes.duplicate(),
			"fouls": stats.fouls.duplicate(), "corners": stats.corners.duplicate(),
			"poss": [roundi(stats.poss[0] / maxf(total, 0.01) * 100.0), roundi(stats.poss[1] / maxf(total, 0.01) * 100.0)]}
		GS.last_result = result
		if human_team == 0:
			GS.record_result(score[0], score[1])
		hud.show_results(result)
		finished.emit(result)

func _second_half() -> void:
	half = 2
	game_time = HALF_GAME
	attack_dir = [-attack_dir[0], -attack_dir[1]]
	for p in players:
		p.stamina = minf(1.0, p.stamina + 0.35)
	_kickoff(1)
	hud.banner("İKİNCİ YARI", 1.5)

# ---------------------------------------------------------------- tekrar
func _record(delta: float) -> void:
	rec_t += delta
	if rec_t < 1.0 / 30.0:
		return
	rec_t = 0.0
	var fr := {"ball": ball.position, "p": []}
	for p in players:
		fr.p.append([p.position, p.facing, p.pose_state()])
	replay_buf.append(fr)
	if replay_buf.size() > 180:
		replay_buf.pop_front()

func _start_replay() -> void:
	if replay_buf.size() < 30:
		_after_goal()
		return
	state = "replay"
	state_t = 0.0
	replay_i = maxf(0.0, replay_buf.size() - 170.0)
	hud.replay(true)
	for p in players:
		p.set_controlled(false)

func _replay_step(delta: float) -> void:
	replay_i += delta * 30.0 * 0.6
	var skip := state_t > 0.6 and (Input.is_action_just_pressed("pass_ball") or Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("shoot"))
	if replay_i >= replay_buf.size() - 1 or skip:
		hud.replay(false)
		_after_goal()
		return
	var i := int(replay_i)
	var f := replay_i - i
	var a: Dictionary = replay_buf[i]
	var b: Dictionary = replay_buf[i + 1]
	ball.position = a.ball.lerp(b.ball, f)
	ball.roll_visual(delta * 0.6)
	for k in players.size():
		var p := players[k]
		var pa: Array = a.p[k]
		var pb: Array = b.p[k]
		p.position = pa[0].lerp(pb[0], f)
		p.facing = lerp_angle(pa[1], pb[1], f)
		p.rotation.y = p.facing
		var ps: Array = pa[2]
		p.apply_pose(ps[0], ps[1], lerpf(ps[2], pb[2][2], f), ps[3], ps[4], ps[5] if ps.size() > 5 else Vector2.ZERO)
	# Sinematik kamera: kale arkası alçak açı
	var bp := ball.position
	var side := signf(bp.x + 0.001)
	var want := Vector3(side * (HX + 9.0), 4.5, bp.z * 0.5 + 8.0)
	camera.position = camera.position.lerp(want, 1.0 - exp(-3.0 * delta))
	camera.look_at(bp + Vector3(0, 0.6, 0), Vector3.UP)
	camera.fov = lerpf(camera.fov, 32.0, delta * 2.0)

func _after_goal() -> void:
	replay_buf.clear()
	camera.fov = 40
	if celebrate_player:
		celebrate_player.anim = "run"
	celebrate_player = null
	if human_team >= 0 and controlled:
		controlled.set_controlled(true)
	_kickoff(kickoff_team)

# ---------------------------------------------------------------- kamera
func cycle_camera() -> void:
	cam_mode = (cam_mode + 1) % 3
	GS.camera_mode = cam_mode
	GS.save()
	hud.banner("KAMERA: " + GS.CAMERA_NAMES[cam_mode], 0.9)

func _camera(delta: float) -> void:
	if Input.is_action_just_pressed("camera"):
		cycle_camera()
	cam_lead = cam_lead.lerp(flat(ball.vel) * 0.45, 1.0 - exp(-1.5 * delta))
	var focus := ball.position + cam_lead
	if state == "goal" and celebrate_player:
		focus = celebrate_player.position
	focus.y = 0
	focus.x = clampf(focus.x, -HX + 6, HX - 6)
	# Kritik sönümlü yay: ani dönüşlerde sarsılmaz, hızlanınca takılmaz.
	var acc := (focus - cam_focus) * 9.0 - cam_vel * 6.0
	cam_vel += acc * delta
	cam_focus += cam_vel * delta
	var near_goal := clampf((absf(cam_focus.x) - 30.0) / 20.0, 0.0, 1.0)
	var height: float = [17.5, 10.0, 28.0][cam_mode]
	var back: float = [19.5, 17.0, 40.0][cam_mode]
	var fov: float = [44.0, 42.0, 38.0][cam_mode]
	if state == "goal":
		height = 7.0
		back = 14.0
		fov = 38.0
	if state != "goal":
		height -= near_goal * 2.0
		back -= near_goal * 3.0
	var want := Vector3(cam_focus.x * 0.9, height, cam_focus.z * 0.35 + HZ * 0.18 + back)
	camera.position = camera.position.lerp(want, 1.0 - exp(-3.0 * delta))
	cam_look = cam_look.lerp(Vector3(cam_focus.x, 0.0, cam_focus.z * 0.72), 1.0 - exp(-6.0 * delta))
	camera.look_at(cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, fov, 1.0 - exp(-3.0 * delta))

func _referee_update(delta: float) -> void:
	var b := ball.position
	var target := Vector3(clampf(b.x * 0.85 - signf(b.z + 0.01) * 7.0, -HX + 4, HX - 4), 0, clampf(b.z * 0.55 - signf(b.z + 0.01) * 9.0, -HZ + 3, HZ - 3))
	var d := flat(target - referee.position)
	var want := Vector3.ZERO
	if d.length() > 1.5:
		want = d.normalized() * minf(d.length() * 0.9, 7.0)
	referee.vel = referee.vel.lerp(want, 1.0 - exp(-3.0 * delta))
	referee.position += referee.vel * delta
	referee.turn_toward(flat(b - referee.position), 6.0, delta)
	referee.tick(delta)

func commentary(text: String) -> void:
	if commentary_cd > 0.0 or hud == null:
		return
	commentary_cd = 2.2
	hud.say(text)

func quit_to_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func restart_match() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
