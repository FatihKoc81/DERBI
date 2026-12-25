extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): R2 çalımları ve top saklamada topun yolu: kare başına en büyük yer değiştirme (oyuncuya göre),
## ayaktan en uzak nokta. Oyuncu koşarken (top önde) ve dururken başlatılır.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await physics_frame
	m.skip_intro()
	for i in 5:
		await physics_frame
	var p = m.teams[0][9]
	var o = m.teams[1][3]
	var sonuc := {}
	for k in 60:
		m.state = "play"
		m.state_t = 5.0
		m.pass_target = null
		m.kick_lock = 0.0
		m.game_time = 600.0
		p.position = Vector3(-10, 0, 0)
		p.vel = Vector3.ZERO
		p.facing = PI / 2
		p.anim = "run"
		p.stun = 0.0
		p.skill_cd = 0.0
		p.skill_dur = 0.0
		m.ball.position = Vector3(-9.5, 0.14, 0)
		m.ball.vel = Vector3.ZERO
		if m.ball.has_method("sifirla"):
			m.ball.sifirla()
		m._gain(p)
		m.controlled = p
		var sakla := k % 6 == 5
		var pv := Vector3.INF
		var pp := Vector3.ZERO
		var ad := ""
		for i in 130:
			var yon: Vector3 = Vector3.RIGHT if i < 60 else [Vector3.RIGHT, Vector3(0.6, 0, 0.8), Vector3(0, 0, 1), Vector3(-1, 0, 0.1), Vector3.ZERO][k % 5]
			m.hud.touch_stick = Vector2(yon.x, yon.z)
			for q in m.players:
				if q != p:
					q.position = Vector3(-45, 0, -30 + q.get_index() % 30)
			if sakla:
				o.position = p.position + Vector3(-1.4, 0, 0.6)
			await physics_frame
			if m.holder != p:
				break
			if i == 62 and not sakla:
				p.skill_cd = 0.0
				m._skill_move(p, yon)
			if i > 60 and sakla:
				p.shield_t = 0.2
			var v: Vector3 = m.ball.position + m.ball.mesh.position
			var rel: Vector3 = v - p.position
			rel.y = 0.0
			if i > 61 and pv != Vector3.INF:
				if p.anim != "run" or sakla:
					ad = "saklama" if sakla else p.anim
				if ad != "":
					var d: Vector3 = (v - pv) - (p.position - pp)
					d.y = 0.0
					if not sonuc.has(ad):
						sonuc[ad] = [0.0, 0.0, 0]
					sonuc[ad][0] = maxf(sonuc[ad][0], d.length())
					sonuc[ad][1] = maxf(sonuc[ad][1], rel.length())
					if i == 63:
						sonuc[ad][2] += 1
			pv = v
			pp = p.position
	m.hud.touch_stick = Vector2.ZERO
	for a in sonuc:
		print("CALIM %-9s x%d | oyuncuya göre bir karede en çok %.2f m | en uzak %.2f m" % [a, sonuc[a][2], sonuc[a][0], sonuc[a][1]])
	quit(0)
