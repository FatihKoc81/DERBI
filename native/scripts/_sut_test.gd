extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): şutların kale çizgisindeki varışı (isabet oranı) ve yay büyüklüğü.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await physics_frame
	m.skip_intro()
	for i in 200:
		await physics_frame
	m.set_physics_process(false)
	m.rng.seed = 3
	for fin in [false, true]:
		for takim in 2:
			var kale := 0
			var yay := 0.0
			var N := 200
			for k in N:
				var p = m.teams[takim][8 + k % 3]
				var d: float = m.dir_of(takim)
				p.position = Vector3(d * (52.5 - 12.0 - (k % 5) * 3.0), 0, -12.0 + (k % 7) * 4.0)
				m.holder = p
				m.ball.position = p.position + Vector3(d * 0.4, 0.14, 0)
				m.ball.vel = Vector3.ZERO
				p.anim = "run"
				m._shoot(p, 0.4 + (k % 4) * 0.2, Vector3(0, 0, 0.7 if k % 2 == 0 else -0.7), fin, 1.0)
				var yol = m.ball.predict_path(2.0, 1.0 / 60.0)
				var a: Vector3 = yol[0]
				var v0: Vector3 = m.ball.vel
				for j in range(1, yol.size()):
					if absf(yol[j].x) >= m.HX:
						if absf(yol[j].z) < 3.5 and yol[j].y < 2.3:
							kale += 1
						var duz := Vector2(v0.x, v0.z).normalized()
						var r := Vector2(yol[j].x - a.x, yol[j].z - a.z)
						yay += absf(r.x * duz.y - r.y * duz.x)
						break
			print("%s %s: kaleyi bulan %d%%, yay ort. %.2f m" % ["plase" if fin else "sert", "insan" if takim == m.human_team else "YZ", 100 * kale / N, yay / N])
	quit(0)
