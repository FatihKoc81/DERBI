extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): ikili mücadele ölçümü. Top sahibi ile en yakın rakibin arası, iç içe geçme süresi, temas sayısı,
## oyuncu yayılışı ve hızı. TOH tohum, SN oyun saniyesi, INSAN=1: insan tarafı yapay analogla (en yakın rakibin üstüne yürür / kaleye sürer)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var insan := OS.get_environment("INSAN") == "1"
	gs.demo = not insan
	gs.human_side = 0
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = int(OS.get_environment("TOH"))
	seed(int(OS.get_environment("TOH")))
	await physics_frame
	m.skip_intro()
	var sn := int(OS.get_environment("SN")) if OS.get_environment("SN") != "" else 200
	var kare := 0
	var ic := 0          # 0.75 m içinde
	var tem := 0         # 1.05 m içinde
	var yan := 0         # temasta yan yana
	var ep := 0
	var enuz := 0
	var cur := 0
	var gen := 0.0
	var der := 0.0
	var hizt := 0.0
	var hn := 0
	var dur := 0
	var yn := 0
	for i in sn * 60:
		if insan and m.controlled != null and m.state == "play":
			var c = m.controlled
			var v := Vector3(m.dir_of(0), 0, 0)
			if m.holder == c:
				v = (m.opp_goal(0) - c.position).normalized() + Vector3(0, 0, sin(i * 0.02) * 0.8)
			else:
				v = m.ball.position - c.position
			v.y = 0
			v = v.normalized()
			m.hud.touch_stick = Vector2(v.x, v.z)
			if i % 200 == 199:
				Input.action_press("pass_ball")
			elif i % 200 == 4:
				Input.action_release("pass_ball")
		await physics_frame
		if m.state != "play":
			if m.state in ["replay", "intro"]:
				Input.action_press("pass_ball")
				await physics_frame
				Input.action_release("pass_ball")
			continue
		if i % 30 == 0:
			for t in 2:
				var x0 := INF
				var x1 := -INF
				var z0 := INF
				var z1 := -INF
				for p in m.teams[t]:
					if p.role == "GK":
						continue
					x0 = minf(x0, p.position.x); x1 = maxf(x1, p.position.x)
					z0 = minf(z0, p.position.z); z1 = maxf(z1, p.position.z)
					var s := Vector2(p.vel.x, p.vel.z).length()
					hizt += s
					hn += 1
					if s < 0.4:
						dur += 1
				gen += z1 - z0
				der += x1 - x0
				yn += 1
		var h = m.holder
		if h == null or h.role == "GK":
			cur = 0
			continue
		kare += 1
		var o = m._nearest_opp(h)
		if o == null:
			continue
		var r: Vector3 = o.position - h.position
		r.y = 0
		var d := r.length()
		if d < 0.75:
			ic += 1
		if d < 1.05:
			if cur == 0:
				ep += 1
			cur += 1
			enuz = maxi(enuz, cur)
			tem += 1
			if absf(r.normalized().dot(h.forward())) < 0.6:
				yan += 1
		else:
			cur = 0
	print("IKILI toplu %.0f sn | iç içe (<0.75 m) %%%.1f | temas (<1.05 m) %%%.1f, %d kez, ort %.2f sn, en uzun %.1f sn, yan yana %%%.0f | yayılış en %.0f boy %.0f m, ort hız %.1f m/s, duran %%%.0f" % [kare / 60.0, 100.0 * ic / maxf(kare, 1), 100.0 * tem / maxf(kare, 1), ep, tem / 60.0 / maxf(ep, 1), enuz / 60.0, 100.0 * yan / maxf(tem, 1), gen / maxf(yn, 1), der / maxf(yn, 1), hizt / maxf(hn, 1), 100.0 * dur / maxf(hn, 1)])
	print("DENGE skor %d-%d şut %d isabet %d" % [m.score[0], m.score[1], m.stats.shots[0] + m.stats.shots[1], m.stats.on_target[0] + m.stats.on_target[1]])
	quit(0)
