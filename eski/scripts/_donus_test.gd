extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): insan oyuncu koşarken analog bir anda başka yöne çekilir; topun yolu ölçülür.
## Dokunuş olmadan yön değiştirme, ayaktan uzaktayken gövdenin dönmesi, kare başına en büyük yer değiştirme, dönüş süresi. YAZ=1 kare kare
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
	var yaz := OS.get_environment("YAZ") == "1"
	for kosu in ["kos", "depar"]:
		for aci in [0, 45, 90, 135, 180]:
			var enuz := 0.0
			var atla := 0.0
			var havada := 0.0      # topun, oyuncudan 0.9 m'den uzaktayken yön değiştirmesi (derece)
			var arka := 0          # top 0.8 m'den uzakken oyuncu ona sırt dönük
			var sureler := []
			var kayip := 0
			for k in 8:
				for q in m.players:
					if q != p:
						q.position = Vector3(-45, 0, -30 + q.get_index() % 30)
						q.vel = Vector3.ZERO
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
				p.stamina = 1.0
				m.ball.position = Vector3(-9.5, 0.14, 0)
				m.ball.vel = Vector3.ZERO
				if m.ball.has_method("sifirla"):
					m.ball.sifirla()
				m._gain(p)
				m.controlled = p
				var pv := Vector3.INF
				var pd := Vector3.ZERO
				var t0 := 70 + k * 4
				var sure := -1
				var yeni := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(aci * (1 if k % 2 == 0 else -1)))
				if kosu == "depar":
					Input.action_press("sprint")
				for i in t0 + 90:
					var yon := Vector3.RIGHT if i < t0 else yeni
					m.hud.touch_stick = Vector2(yon.x, yon.z)
					for q in m.players:
						if q != p:
							q.position = Vector3(-45, 0, -30 + q.get_index() % 30)
					await physics_frame
					if m.holder != p:
						kayip += 1
						break
					var b = m.ball
					var v: Vector3 = b.position + b.mesh.position
					v.y = 0.0
					var rel: Vector3 = v - p.position
					rel.y = 0.0
					if i > t0 - 5:
						enuz = maxf(enuz, rel.length())
						if rel.length() > 0.8 and p.forward().angle_to(rel) > deg_to_rad(75.0):
							arka += 1
						if pv != Vector3.INF:
							var d: Vector3 = v - pv
							atla = maxf(atla, d.length())
							if d.length() > 0.02 and pd.length() > 0.02 and rel.length() > 0.95:
								havada = maxf(havada, rad_to_deg(d.angle_to(pd)))
							pd = d
						if sure < 0 and i > t0 and p.vel.length() > 2.0 and p.vel.angle_to(yeni) < deg_to_rad(15.0):
							sure = i - t0
						if yaz and k == 0 and kosu == "depar" and aci == 135:
							print("%3d uz %.2f top (%.2f,%.2f) oyuncu (%.2f,%.2f) hız %.1f bakış %.0f" % [i - t0, rel.length(), v.x, v.z, p.position.x, p.position.z, p.vel.length(), rad_to_deg(p.facing)])
					pv = v
				Input.action_release("sprint")
				if sure > 0:
					sureler.append(sure / 60.0)
			m.hud.touch_stick = Vector2.ZERO
			sureler.sort()
			print("DONUS %-5s %3d° | en uzak %.2f m | bir karede en çok %.2f m | uzaktayken yön kırma %3.0f° | sırtı dönük kare %3d | dönüş %.2f sn | kayıp %d" % [kosu, aci, enuz, atla, havada, arka, sureler[sureler.size() / 2] if sureler.size() > 0 else -1.0, kayip])
	quit(0)
