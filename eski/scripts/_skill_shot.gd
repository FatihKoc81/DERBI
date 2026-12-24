extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): çalımların kare kare görünümü (gerçek maç mantığıyla). MV=isim, SHOT_DIR
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = 2
	gs.demo = false
	gs.time_of_day = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.skip_intro()
	for i in 5:
		await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.hud.visible = false
	var p: Footballer = m.teams[0][9]
	var o: Footballer = m.teams[1][4]
	for mv in OS.get_environment("MV").split(","):
		var ims := []
		m.state = "play"
		for q in m.players:
			if q != p and q != o:
				q.position = Vector3(40, 0, 30)
				q.visible = false
		p.position = Vector3(0, 0, 0)
		p.facing = 0.0
		p.vel = Vector3(0, 0, 5.0)
		p.anim = "run"
		p.skill_cd = 0.0
		p.stun = 0.0
		o.position = Vector3(0.0, 0, 3.0)
		o.facing = PI
		o.vel = Vector3.ZERO
		o.anim = "run"
		m.holder = p
		m._set_controlled(p)
		m.ball.position = Vector3(0, 0.14, 0.5)
		m.drib_owner = p
		var st := Vector3(0, 0, -1) if mv in ["drag", "cruyff"] else Vector3.ZERO
		if mv == "shield":
			o.position = Vector3(-0.2, 0, -1.3)
		else:
			var tries := 0
			while p.anim != mv and tries < 400:
				p.skill_cd = 0.0
				p.anim = "run"
				p.vel = Vector3(0, 0, 6.5)
				m._skill_move(p, st)
				tries += 1
			p.vel = Vector3(0, 0, 5.0)
		var L := PlayerModel.anim_length(mv) if mv != "shield" else 1.2
		var N := 10
		var fr := int(round(L * 60.0))
		var start := p.position
		for i in fr + 6:
			if mv == "shield":
				p.shield_t = 0.12
			m._accel(p, Vector3(0, 0, 0) if mv == "shield" else p.skill_v, 1.0 / 60.0, true)
			p.position += p.vel / 60.0
			m._ball_update(1.0 / 60.0)
			p.tick(1.0 / 60.0)
			o.tick(1.0 / 60.0)
			if i % maxi(1, int((fr + 6) / float(N))) == 0 and ims.size() < N:
				p._apply()
				o._apply()
				var c := p.position
				m.camera.look_at_from_position(c + Vector3(2.6, 1.7, 3.4), c + Vector3(0, 0.8, 0.2))
				m.camera.fov = 34
				await process_frame
				await process_frame
				var im := root.get_viewport().get_texture().get_image()
				ims.append(im.get_region(Rect2i(390, 60, 500, 640)))
		var sh := Image.create(250 * N, 320, false, ims[0].get_format())
		for i in ims.size():
			ims[i].resize(250, 320)
			sh.blit_rect(ims[i], Rect2i(0, 0, 250, 320), Vector2i(i * 250, 0))
		sh.save_png(dir + "/s_%s.png" % mv)
	quit(0)
