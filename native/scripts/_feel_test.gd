extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): hareket hissi ölçümü — tam CPU maçında kayma (hız yönü ile bakış farkı),
## top sürmede topun ayağa uzaklığı ve topun yön değiştirme şekli. FRAMES ortam değişkeni.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 0
	if OS.get_environment("HOME_T") != "":
		gs.home_team = int(OS.get_environment("HOME_T"))
		gs.away_team = int(OS.get_environment("AWAY_T"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	var N := int(OS.get_environment("FRAMES")) if OS.get_environment("FRAMES") != "" else 6000
	var fast := 0
	var skate30 := 0
	var skate60 := 0
	var back := 0
	var shot_n := [0, 0]
	var sh_d := {}
	var sh_g := {}
	var last_shot_b := ""
	var sc_prev := 0
	var stop_k := {}
	var rk_k := {}
	var last_rk := ""
	var sk_cat := {}
	var drib := 0
	var dsum := 0.0
	var dmax := 0.0
	var glued := 0
	var prev_bv := Vector3.ZERO
	var ball_turns := 0
	var turn_big := 0
	var poss := 0
	var fdrib := 0
	var last_holder = null
	var own_team := -1
	var free_cause := ""
	var causes := {}
	var restarts := 0
	var was_play := true
	var runs := [0, 0]
	var was_run := {}
	var thr := [0, 0]
	var pk := {}
	var pk_ok := {}
	var pend_kind := ""
	var pend_team := -1
	var pend_shots := 0
	var was_pass := false
	for f in N:
		await physics_frame
		var ns: int = m.stats.shots[0] + m.stats.shots[1]
		if ns > shot_n[0]:
			var shooter = m.last_touch
			if shooter != null:
				var dg: float = m.dist2d(shooter.position, m.opp_goal(shooter.team))
				last_shot_b = "<11" if dg < 11.0 else ("11-18" if dg < 18.0 else ("18-25" if dg < 25.0 else ">25"))
				sh_d[last_shot_b] = sh_d.get(last_shot_b, 0) + 1
			shot_n[0] = ns
		var gsum: int = m.score[0] + m.score[1]
		if gsum > sc_prev:
			sc_prev = gsum
			sh_g[last_shot_b] = sh_g.get(last_shot_b, 0) + 1
		if m.state != "play":
			if was_play:
				restarts += 1
				stop_k[m.state] = stop_k.get(m.state, 0) + 1
			if m.state == "restart" and m.restart_kind != last_rk:
				rk_k[m.restart_kind] = rk_k.get(m.restart_kind, 0) + 1
			last_rk = m.restart_kind if m.state == "restart" else ""
			was_play = false
			pend_kind = ""
			last_holder = null
			own_team = -1
			continue
		was_play = true
		for q in m.players:
			if q.run_t > 0.0 and not was_run.get(q, false):
				runs[q.team] += 1
			was_run[q] = q.run_t > 0.0
		var ip: bool = m.pass_target != null
		if ip and not was_pass:
			pk[m.pass_kind] = pk.get(m.pass_kind, 0) + 1
			if m.last_touch != null:
				pend_kind = m.pass_kind
				pend_team = m.last_touch.team
				pend_shots = m.stats.shots[0] + m.stats.shots[1]
		was_pass = ip
		if pend_kind != "":
			var ns2: int = m.stats.shots[0] + m.stats.shots[1]
			if ns2 > pend_shots:
				pk_ok[pend_kind] = pk_ok.get(pend_kind, 0) + 1
				pend_kind = ""
			elif m.holder != null:
				if m.holder.team == pend_team:
					pk_ok[pend_kind] = pk_ok.get(pend_kind, 0) + 1
				pend_kind = ""
		var hh = m.holder
		if hh == null and last_holder != null:
			free_cause = ("pas_" + m.pass_kind) if m.pass_target != null else ("şut" if m.shot_live else "serbest")
		if hh != null and own_team >= 0 and hh.team != own_team:
			var c: String = "kapma" if last_holder != null else free_cause
			causes[c] = causes.get(c, 0) + 1
		if hh != null:
			own_team = hh.team
		for p in m.players:
			if p.busy() or p.role == "GK":
				continue
			var v := Vector3(p.vel.x, 0, p.vel.z)
			if v.length() < 3.0:
				continue
			fast += 1
			var ang: float = absf(wrapf(atan2(v.x, v.z) - p.facing, -PI, PI))
			if ang > deg_to_rad(30):
				skate30 += 1
				var cat := "jockey" if p.stance == 1 else ("holder" if p == m.holder else ("ctrl" if p == m.controlled else "ai"))
				if p.stance != 0 and p.stance != 1: cat = "st%d" % p.stance
				sk_cat[cat] = sk_cat.get(cat, 0) + 1
			if ang > deg_to_rad(60): skate60 += 1
			if ang > deg_to_rad(120): back += 1
		var h = m.holder
		if h != null and h.role != "GK" and Vector3(h.vel.x,0,h.vel.z).length() > 1.6:
			fdrib += 1
		if h != null and h.role != "GK":
			if h != last_holder:
				poss += 1
			drib += 1
			var d: float = Vector2(m.ball.position.x - h.position.x, m.ball.position.z - h.position.z).length()
			dsum += d
			dmax = maxf(dmax, d)
			var bv := Vector3(m.ball.vel.x, 0, m.ball.vel.z)
			if bv.length() > 2.0 and prev_bv.length() > 2.0:
				var a: float = absf(bv.signed_angle_to(prev_bv, Vector3.UP))
				if a > deg_to_rad(1.0): ball_turns += 1
				if a > deg_to_rad(8.0): turn_big += 1
			prev_bv = bv
		else:
			prev_bv = Vector3.ZERO
		last_holder = h
	print("FEEL: hızlı kare·oyuncu %d, kayma>30° %.1f%%, >60° %.1f%%, geri >120° %.1f%%" % [fast, 100.0 * skate30 / maxf(fast, 1), 100.0 * skate60 / maxf(fast, 1), 100.0 * back / maxf(fast, 1)])
	print("KAYMA türü: %s" % str(sk_cat))
	print("DURMA: %s, yeniden başlama: %s, oyun süresi %.0f sn" % [str(stop_k), str(rk_k), m.game_time])
	print("ŞUT MESAFESİ: şut %s, gol %s" % [str(sh_d), str(sh_g)])
	print("DRIB: %d kare, top-ayak ort %.2f m, en çok %.2f m, top yönü dönen kare %d (>8° %d), top sahipliği %d, skor %s, şut %s, pas %s" % [drib, dsum / maxf(drib, 1), dmax, ball_turns, turn_big, poss, str(m.score), str(m.stats.shots) if "stats" in m else "?", str(m.stats.passes) if "stats" in m else "?"])
	print("DOKUNUŞ: %d (hızlı top sürme %d kare)" % [m.drib_touches, fdrib])
	print("KAYIP: %s, oyun durması %d" % [str(causes), restarts])
	var sv := 0
	var ont := 0
	var sh := 0
	for pl in m.players:
		sv += int(pl.ms.kurtaris)
		ont += int(pl.ms.isabet)
		sh += int(pl.ms.sut)
	print("KALECİ: şut %d, isabetli %d, kurtarış %d, gol %d" % [sh, ont, sv, m.score[0] + m.score[1]])
	print("KOŞU: savunma arkasına koşu %s, pas türleri %s" % [str(runs), str(pk)])
	print("PAS SONUCU (arkadaşa ulaştı ya da şuta dönüştü): %s" % str(pk_ok))
	quit(0)
