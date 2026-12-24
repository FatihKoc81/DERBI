extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): gol → sevinç → tekrar akışında kamera. Her 0,5 sn'de küçük kare; ayrıca kameranın en hızlı dönüşü (derece/sn).
## SHOT_DIR, TOD, Q, SHOTS=0: yalnız ölç
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.time_of_day = int(OS.get_environment("TOD"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = int(OS.get_environment("TOHUM")) if OS.get_environment("TOHUM") != "" else 5
	seed(5)
	m.skip_intro()
	for i in 420:
		await physics_frame
	# ceza alanından plase şut
	m.state = "play"
	var p = m.teams[0][9]
	var d: float = m.dir_of(0)
	p.position = Vector3(d * 36.0, 0, 7)
	p.facing = PI / 2 * d
	m.ball.position = p.position + Vector3(d * 0.4, 0.14, 0)
	m.ball.vel = Vector3.ZERO
	m._gain(p)
	for i in 25:
		await physics_frame
	var g = m.keeper_of(1)
	g.position = Vector3(d * 53, 0, -3.4)
	g.stun = 3.0
	m._shoot(p, 0.75, Vector3(0, 0, -0.6), true, 1.0)
	var n := 0
	var son: Basis = m.camera.global_basis
	var hiz := []
	var st := ""
	var kes := 0
	for i in 1500:
		await physics_frame
		if m.state != st:
			print("%.2f sn: %s" % [i / 60.0, m.state])
			st = m.state
		var a := rad_to_deg(son.get_rotation_quaternion().angle_to(m.camera.global_basis.get_rotation_quaternion())) * 60.0
		son = m.camera.global_basis
		if m.state in ["goal", "replay"]:
			if a > 600.0:
				kes += 1
			else:
				hiz.append(a)
		if i % 30 == 0 and n < 40 and OS.get_environment("SHOTS") != "0":
			var im := root.get_viewport().get_texture().get_image()
			im.resize(480, 480 * im.get_height() / im.get_width())
			im.save_jpg("%s/t%02d.jpg" % [OS.get_environment("SHOT_DIR"), n], 0.9)
			n += 1
		if m.state == "restart" and i > 200:
			break
	hiz.sort()
	print("dönüş ortanca %.1f, %%95 %.1f, en çok %.1f derece/sn; kesme %d" % [hiz[hiz.size() / 2], hiz[int(hiz.size() * 0.95)], hiz[-1], kes])
	quit(0)
