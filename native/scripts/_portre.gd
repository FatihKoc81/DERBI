extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): gerçek maç ışığında yakın portreler, tek sayfada. SHOT_DIR, TOD, TAKIM (0..15), YAW (derece), EXPR, UZAK (m), BAS (ilk oyuncu), TERS=1 (güneş arkada)
func _initialize() -> void:
	call_deferred("_run")
func _e(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = int(_e("Q", "2"))
	gs.demo = true
	gs.time_of_day = int(_e("TOD", "0"))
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
	if _e("SADE", "1") == "1":      # hızlı: stadyum çizilmez, ışık aynı kalır
		for g in m.find_children("*", "GeometryInstance3D", true, false):
			g.visible = false
	var tk := int(_e("TAKIM", "0"))
	var sq: Array = Teams.squad(tk)
	var S := int(_e("S", "480"))
	var N := int(_e("N", "12"))
	var sheet := Image.create(S * mini(N, 4), S * ((N + 3) / 4), false, Image.FORMAT_RGB8)
	var uz := float(_e("UZAK", "0.95"))
	print("SURE hazır ", Time.get_ticks_msec())
	for k in N:
		var d: Dictionary = sq[(k + int(_e("BAS", "0"))) % sq.size()]
		var md := PlayerModel.new()
		m.add_child(md)
		md._seed = 1.3 + k * 0.9
		md.build(d.look, m.team_data[0], 0)
		md.set_number(d.number, d.name)
		md.position = Vector3(2.0, 0, 6.0)
		md.rotation.y = (PI if _e("TERS", "0") == "1" else 0.0) + deg_to_rad(float(_e("YAW", "0"))) + [0.0, 0.5, -0.35, 0.8][k % 4]
		md.near_cam = true
		md.yakin(true)
		md.pose("run", k * 0.7, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
		if _e("AYAR", "") != "":
			var ay := _e("AYAR", "").split_floats(",")
			md.face_mat.set_shader_parameter("ayar", Vector4(ay[0], ay[1], ay[2], ay[3]))
		if _e("EXPR", "") != "":
			var ea := _e("EXPR", "").split_floats(",")
			md.face_mat.set_shader_parameter("face_e", Vector4(ea[0], ea[1], ea[2], ea[3]))
			md.face_mat.set_shader_parameter("head_b", md.skel.get_bone_global_pose(PlayerModel.B_HEAD).basis.orthonormalized())
		var h: float = md.scale.y
		m.camera.fov = float(_e("FOV", "22"))
		m.camera.look_at_from_position(md.position + Vector3(0, 1.67 * h, uz * (-1.0 if _e("TERS", "0") == "1" else 1.0)), md.position + Vector3(0, 1.655 * h, 0))
		print("SURE kur ", Time.get_ticks_msec())
		for i in int(_e("BEKLE", "3")):
			await process_frame
		var im := root.get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var w := im.get_width()
		var hh := im.get_height()
		im = im.get_region(Rect2i((w - hh) / 2, 0, hh, hh))
		im.resize(S, S, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, S, S), Vector2i(k % 4 * S, k / 4 * S))
		print("SURE ", k, " ", Time.get_ticks_msec())
		md.free()
	sheet.save_png(OS.get_environment("SHOT_DIR") + "/portre.png")
	quit(0)
