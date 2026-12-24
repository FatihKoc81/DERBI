extends SceneTree
## Geliştirici aracı: oyuncu modellerini farklı poz ve formalarla çizer (dışa aktarılmaz).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.35, 0.45, 0.6)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.18, 0.42, 0.16)
	g.material_override = gm
	w.add_child(g)
	var kits := [
		{"shirt": Color(0.75, 0.05, 0.08), "shirt2": Color(1, 0.85, 0.1), "pattern": 1, "trim": Color(1, 0.85, 0.1), "shorts": Color(0.75, 0.05, 0.08), "socks": Color(0.75, 0.05, 0.08)},
		{"shirt": Color(0.05, 0.15, 0.55), "shirt2": Color(1, 1, 1), "pattern": 2, "trim": Color(1, 1, 1), "shorts": Color(1, 1, 1), "socks": Color(0.05, 0.15, 0.55)},
		{"shirt": Color(0.1, 0.1, 0.1), "shirt2": Color(1, 1, 1), "pattern": 6, "trim": Color(1, 1, 1), "shorts": Color(0.1, 0.1, 0.1), "socks": Color(0.1, 0.1, 0.1), "boots": Color(0.95, 0.4, 0.05)},
		{"shirt": Color(0.1, 0.75, 0.3), "shirt2": Color(1, 1, 1), "pattern": 0, "trim": Color(0.05, 0.05, 0.05), "shorts": Color(0.05, 0.05, 0.05), "socks": Color(0.1, 0.75, 0.3), "keeper": true},
	]
	var poses := [["run", 0.0, 0.0, 0.0], ["run", 0.0, 1.2, 7.5], ["shot", 0.2, 0.0, 2.0], ["shot", 0.27, 0.0, 2.0],
		["slide", 0.4, 0.0, 0.0], ["dive", 0.33, 0.0, 0.0], ["header", 0.22, 0.0, 0.0], ["cel_slide", 1.0, 0.0, 0.0],
		["run", 0.0, 2.5, 4.0], ["throw", 0.3, 0.0, 0.0], ["fall", 0.8, 0.0, 0.0], ["dejected", 1.0, 0.0, 0.0]]
	var models := []
	for i in poses.size():
		var m := PlayerModel.new()
		w.add_child(m)
		var look := {"hair_style": i % 6, "hair_color": i % 6, "skin": i % 6, "beard": 1.0 if i % 3 == 0 else 0.0}
		m.build(look, kits[i % 4], 0)
		m.set_number(i * 7 + 3)
		var col := i % 4
		var rowi := i / 4
		m.position = Vector3(col * 1.6 - 2.4, 0, -rowi * 2.4)
		var P: Array = poses[i]
		var stance := PlayerModel.ST_GK if (i % 4 == 3 and P[0] == "run" and P[3] == 0.0) else 0
		m.pose(P[0], P[1], P[2], P[3], 1.0, Vector2.ZERO, Vector2(0, P[3]), Vector2.ZERO, stance)
		models.append(m)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	var views := [[Vector3(0, 2.2, 7.5), Vector3(0, 0.9, -2.4), "front"], [Vector3(0, 3.0, -12.5), Vector3(0, 0.9, -2.4), "back"],
		[Vector3(9, 3.5, -2.4), Vector3(0, 0.8, -2.4), "side"], [Vector3(-2.4, 1.75, 1.6), Vector3(-2.4, 1.55, 0), "face"],
		[Vector3(-0.8, 1.6, -1.6), Vector3(-0.8, 1.2, 0), "back_close"], [Vector3(-2.4, 1.5, 1.4), Vector3(-2.4, 1.3, 0), "chest"]]
	for v in views:
		cam.look_at_from_position(v[0], v[1])
		for i in 6:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(dir + "/" + v[2] + ".png")
	quit(0)
