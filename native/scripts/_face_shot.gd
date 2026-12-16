extends SceneTree
## Geliştirici aracı: altı yüz varyantını yakından çizer (dışa aktarılmaz). SHOT_DIR, ROT (derece)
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
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var skins := [1, 0, 2, 4, 5, 1]
	var faces := [0, 1, 2, 0, 1, 2]
	for i in 6:
		var m := PlayerModel.new()
		w.add_child(m)
		var look := {"hair_style": [0, 2, 1, 3, 0, 4][i], "hair_color": [0, 2, 1, 0, 0, 3][i], "skin": skins[i], "face": faces[i], "beard": 0.7 if i % 2 == 1 else 0.0}
		m.build(look, {"shirt": Color(0.75, 0.05, 0.08), "trim": Color(1, 1, 1), "shorts": Color(1, 1, 1)}, 0)
		m.set_number(10)
		m.position = Vector3(i * 0.62 - 1.55, 0, 0)
		m.rotation.y = deg_to_rad(float(OS.get_environment("ROT")))
		var an := OS.get_environment("ANIM")
		m.pose(an if an != "" else "run", float(OS.get_environment("T")) + i * 0.7, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
		print(i, " variant ", m.variant)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 30
	cam.look_at_from_position(Vector3(0, float(OS.get_environment("CY")) if OS.get_environment("CY") != "" else 1.62, float(OS.get_environment("CZ")) if OS.get_environment("CZ") != "" else 3.5), Vector3(0, float(OS.get_environment("LY")) if OS.get_environment("LY") != "" else 1.5, 0))
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/faces.png")
	cam.look_at_from_position(Vector3(-0.93, 1.68, 0.5), Vector3(-0.93, 1.64, 0))
	for i in 4:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/face0.png")
	quit(0)
