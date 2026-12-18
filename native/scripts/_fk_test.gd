extends SceneTree
## Geliştirici aracı: insan direkt serbest vuruşu sonuçları (gol / baraj / kaleci / dışarı). POW ortam değişkeni (varsayılan 0.75).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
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
	var ht: int = m.human_team
	var d: float = m.dir_of(ht)
	var pow_s := OS.get_environment("POW")
	var pw := float(pow_s) if pow_s != "" else 0.75
	var res := {}
	var N := 48
	for k in N:
		var dist: float = [18.0, 21.0, 24.0, 27.0][k % 4]
		var zz: float = [0.0, 6.0, -9.0][(k / 4) % 3]
		var pos: Vector3 = m.opp_goal(ht) - Vector3(d * dist, 0, -zz)
		m.state = "play"
		m.shot_live = false
		m._begin_restart("free_kick", ht, pos)
		for f in 70:
			await physics_frame
			if m.state == "restart" and m.state_t > 0.9:
				break
		var taker = m.restart_taker
		m._set_controlled(taker)
		var g: Vector3 = m.opp_goal(ht)
		taker.facing = atan2(g.x - taker.position.x, g.z - taker.position.z)
		var g0: int = m.score[ht]
		m._restart_go()
		m.fk_shot = OS.get_environment("OLD") == "" and not m.wall.is_empty()
		m._human_shoot(pw)
		var out := "?"
		var wx: float = 0.0
		for q in m.wall: wx += q.position.x
		wx /= maxf(1.0, float(m.wall.size()))
		var pw_logged := false
		var px: float = m.ball.position.x
		for f in 420:
			await physics_frame
			var bx: float = m.ball.position.x
			if OS.get_environment("FKDBG") != "" and not pw_logged and (bx - wx) * d >= 0.0:
				pw_logged = true
				print("  duvar hizası y=%.2f vel=%s" % [m.ball.position.y, m.ball.vel])
			px = bx
			if m.score[ht] != g0:
				out = "gol"
				break
			if m.last_touch != null and m.last_touch.team != ht:
				out = "kaleci" if m.last_touch.role == "GK" else ("baraj" if m.wall.has(m.last_touch) else "blok")
				break
			if m.holder != null and m.holder.team != ht:
				out = "kaleci" if m.holder.role == "GK" else "blok"
				break
			if m.state != "play":
				out = "dışarı"
				break
		res[out] = res.get(out, 0) + 1
		if OS.get_environment("FKDBG") != "": print("  sonuç %s, top %s vel %s holder %s lt %s state %s" % [out, m.ball.position, m.ball.vel, m.holder.role if m.holder else "-", (m.last_touch.role + str(m.last_touch.team)) if m.last_touch else "-", m.state])
		for f in 5:
			await physics_frame
	print("SERBEST VURUŞ (güç %.2f, %d deneme): %s" % [pw, N, str(res)])
	quit()
