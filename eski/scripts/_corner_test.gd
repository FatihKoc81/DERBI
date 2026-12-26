extends SceneTree
## Geliştirici aracı: YZ kornerlerinin sonucu (gol / şut / hücum topu tutar / savunma uzaklaştırır / kaleci alır).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var hum := OS.get_environment("HUMAN") == "1"
	var shoot_btn := OS.get_environment("SHOOT") == "1"
	gs.demo = not hum
	gs.human_side = 0
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	for i in 5:
		await physics_frame
	var res := {}
	var kinds := {}
	var N := 40
	for k in N:
		var team: int = m.human_team if hum else k % 2
		var g: Vector3 = m.opp_goal(team)
		var pos := Vector3(g.x, 0, (1.0 if (k / 2) % 2 == 0 else -1.0) * (m.HZ - 0.3))
		m.state = "play"
		m.shot_live = false
		m._begin_restart("corner", team, pos)
		var s0: int = m.stats.shots[team]
		var g0: int = m.score[team]
		var started := false
		var out := "?"
		var pressed := false
		for f in 600:
			await physics_frame
			if hum and m.state == "restart" and m.state_t > 1.3:
				m._restart_go()
				m._cross(m.restart_taker, Vector3.ZERO)
			if m.state == "play":
				started = true
			if hum and shoot_btn and started and not pressed and m.holder == null and m.pass_target != null \
					and m.dist2d(m.ball.position, m.pass_target.position) < 6.0:
				pressed = true
				m.buffered = "shoot"
				m.buffered_t = 0.7
			if not started:
				continue
			if m.score[team] != g0:
				out = "gol"
				break
			if m.stats.shots[team] != s0:
				var lk = m.last_kicker
				var kind: String = String(lk.anim) if lk else "?"
				kinds[kind] = kinds.get(kind, 0) + 1
				out = "şut"
				for f2 in 240:
					await physics_frame
					if m.score[team] != g0:
						out = "şut→gol"
						break
					if m.state != "play" and m.state != "goal":
						break
				break
			if m.holder != null:
				out = "hücum tutar" if m.holder.team == team else ("kaleci alır" if m.holder.role == "GK" else "savunma alır")
				break
			if m.last_touch != null and m.last_touch.team != team:
				out = "kaleci" if m.last_touch.role == "GK" else "savunma uzaklaştırır"
				break
			if m.state != "play":
				out = "dışarı"
				break
		res[out] = res.get(out, 0) + 1
	print("KORNER%s (%d): %s" % [(" İNSAN" + (" ŞUT" if shoot_btn else "")) if hum else "", N, str(res)], " türler ", str(kinds))
	quit()
