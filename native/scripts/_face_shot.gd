extends SceneTree
## Geliştirici aracı: altı yüz varyantını yakından çizer (dışa aktarılmaz). SHOT_DIR, ROT (derece), EXPR=göz,ağız,gülüş,kaş
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.33, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.68)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 8.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.09
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	var fl := DirectionalLight3D.new()
	fl.rotation = Vector3(-0.7, 2.6, 0)
	fl.light_energy = 0.28
	w.add_child(fl)
	sun.shadow_enabled = true
	sun.light_energy = 1.25
	w.add_child(sun)
	var skins := [1, 0, 2, 4, 5, 1]
	var faces := [0, 1, 2, 0, 1, 2]
	for i in 6:
		var m := PlayerModel.new()
		w.add_child(m)
		var look := {"hair_style": [0, 2, 1, 3, 0, 4][i] if OS.get_environment("SET") != "1" else [5, 4, 0, 0, 3, 1][i], "hair_color": [0, 2, 1, 0, 0, 3][i], "skin": skins[i], "face": faces[i], "beard": 0.7 if i % 2 == 1 else 0.0}
		m.build(look, {"shirt": Color(0.75, 0.05, 0.08), "trim": Color(1, 1, 1), "shorts": Color(1, 1, 1)}, 0)
		m.set_number(10 - i, ["YILDIZ", "ÇETİNKAYA", "ŞAHİN", "GÜNEŞ", "ÖZ", "DEMİR"][i])
		PlayerModel.plate_flush()
		m.position = Vector3(i * 0.62 - 1.55, 0, 0)
		m.rotation.y = deg_to_rad(float(OS.get_environment("ROT")))
		var an := OS.get_environment("ANIM")
		m.pose(an if an != "" else "run", float(OS.get_environment("T")) + i * 0.7, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
		if OS.get_environment("EXPR") != "":
			var ea := OS.get_environment("EXPR").split_floats(",")
			m.sp("face_e", Vector4(ea[0], ea[1], ea[2], ea[3]))
			m.sp("head_b", m.skel.get_bone_global_pose(PlayerModel.B_HEAD).basis)
		print(i, " variant ", m.variant)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 30
	cam.look_at_from_position(Vector3(0.0, float(OS.get_environment("CY")) if OS.get_environment("CY") != "" else 1.62, float(OS.get_environment("CZ")) if OS.get_environment("CZ") != "" else 3.5), Vector3(0, float(OS.get_environment("LY")) if OS.get_environment("LY") != "" else 1.5, 0))
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/faces.png")
	for k in 6:
		cam.look_at_from_position(Vector3(k * 0.62 - 1.55 + 0.25, 1.7, 0.95), Vector3(k * 0.62 - 1.55, 1.63, 0))
		cam.fov = 22
		for i in 3:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(dir + "/yuz%d.png" % k)
	cam.look_at_from_position(Vector3(-0.93, 1.68, 0.5), Vector3(-0.93, 1.64, 0))
	for i in 4:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/face0.png")
	quit(0)
