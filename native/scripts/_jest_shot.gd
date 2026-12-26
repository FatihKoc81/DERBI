extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): beden dili duruşları tek sayfada, önden ve çaprazdan. SHOT_DIR, LISTE=1,2,3 ya da ANIM=cel_kulak,cel_arma (T)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 2
	gs.demo = true
	gs.time_of_day = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	m.skip_intro()
	for i in 4:
		await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.hud.visible = false
	for p in m.players:
		p.visible = false
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		if g.get_aabb().size.x < 60.0:
			g.visible = false
	var l: Array = []
	if OS.get_environment("ANIM") != "":
		for a in OS.get_environment("ANIM").split(","):
			l.append(a)
	else:
		for a in (OS.get_environment("LISTE") if OS.get_environment("LISTE") != "" else "1,2,3,4,5,6,7,8,10,12,13,14,15").split(","):
			l.append(int(a))
	var kol := 7 if OS.get_environment("EL") == "" else 4
	var W := 270 if OS.get_environment("EL") == "" else 480
	var H := 480
	var sheet := Image.create(W * kol, H * 2 * ceili(float(l.size()) / kol), false, Image.FORMAT_RGB8)
	var sq: Array = Teams.squad(0)
	for k in l.size():
		var d: Dictionary = sq[(k + 1) % sq.size()]
		var md := PlayerModel.new()
		m.add_child(md)
		md._seed = 1.3 + k * 0.9
		md.build(d.look, m.team_data[0], 0)
		md.position = Vector3(2.0, 0, 6.0)
		md.yakin(true)
		var ts := float(OS.get_environment("T")) if OS.get_environment("T") != "" else 1.0
		if l[k] is int:
			md.jest = Vector2(l[k], 1.0)
			md.pose("run", ts, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
		else:
			md.pose(l[k], ts, 1.2, float(OS.get_environment("HIZ")), float(OS.get_environment("SIDE")) if OS.get_environment("SIDE") != "" else 1.0, Vector2.ZERO, Vector2(0, float(OS.get_environment("HIZ"))), Vector2.ZERO, 0)
		m.camera.fov = 22.0 if OS.get_environment("EL") == "" else 11.0
		for y in 2:
			md.rotation.y = 0.15 if y == 0 else 1.15
			var hy := 0.95 if OS.get_environment("EL") == "" else float(OS.get_environment("EL"))      # EL=1.2: ellerin yüksekliği, yakın
			m.camera.look_at_from_position(md.position + Vector3(0, hy + 0.1, 5.4), md.position + Vector3(0, hy, 0))
			for i in int(OS.get_environment("BEKLE")) if OS.get_environment("BEKLE") != "" else 3:
				await process_frame
			var im := root.get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var hh := im.get_height()
			var ww := hh * W / H
			im = im.get_region(Rect2i((im.get_width() - ww) / 2, 0, ww, hh))
			im.resize(W, H, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k % kol * W, (k / kol * 2 + y) * H))
		md.free()
	sheet.save_png(OS.get_environment("SHOT_DIR") + "/jest.png")
	quit(0)
