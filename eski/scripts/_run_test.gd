extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): insan oyuncu topla düz çizgide kaleye depar atar (çalım yok).
## YZ savunması topu ne sıklıkla ve nerede alıyor? Ceza sahasına (kaleye 16 m) toplu varış oranı ölçülür.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 0
	if OS.get_environment("DIFF") != "":
		gs.difficulty = int(OS.get_environment("DIFF"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	m.skip_intro()
	for i in 5:
		await physics_frame
	var ht: int = m.human_team
	var d: float = m.dir_of(ht)
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 30
	var reached := 0
	var lost_at := []
	var times := []
	Input.action_press("sprint")
	for k in N:
		m.state = "play"
		m.state_t = 10.0
		m.shot_live = false
		m.pass_target = null
		m.offside_flag = null
		m.kick_lock = 0.0
		for p in m.players:
			p.position = m.formation_pos(p, true)
			p.vel = Vector3.ZERO
			p.stun = 0.0
			p.anim = "run"
			p.stamina = 1.0
		var mf = null
		for q in m.teams[ht]:
			if q.role == "MID" and mf == null: mf = q
		var zz: float = [-12.0, -5.0, 0.0, 6.0, 13.0][k % 5]
		mf.position = Vector3(d * (2.0 + (k % 3) * 6.0), 0, zz)
		mf.facing = atan2(d, 0.0)
		m.holder = mf
		m._set_controlled(mf)
		m.ball.position = mf.position + mf.forward() * 0.45 + Vector3(0, 0.11, 0)
		m.ball.vel = Vector3.ZERO
		# YZ bir an yerleşsin
		var ok := false
		var t := 0.0
		for f in 900:
			var want: Vector3 = m.flat(m.opp_goal(ht) - mf.position).normalized()
			var b: Basis = m.camera.global_transform.basis
			var r := Vector3(b.x.x, 0, b.x.z).normalized()
			var fw := Vector3(-b.z.x, 0, -b.z.z).normalized()
			m.hud.touch_stick = Vector2(want.dot(r), -want.dot(fw))
			await physics_frame
			t += 1.0 / 60.0
			if m.state != "play":
				break
			if m.holder != mf:
				if m.holder != null and m.holder.team != ht or m.holder == null and m.last_touch != null and m.last_touch.team != ht:
					lost_at.append(int(m.dist2d(mf.position, m.opp_goal(ht))))
					break
			if m.holder == mf and m.dist2d(mf.position, m.opp_goal(ht)) < 16.0:
				ok = true
				break
		times.append(t)
		reached += int(ok)
	Input.action_release("sprint")
	lost_at.sort()
	print("DEPAR (zorluk %d): %d/%d ceza sahasına toplu vardı; kayıp mesafeleri (kaleye m) %s" % [gs.difficulty, reached, N, str(lost_at)])
	quit(0)
