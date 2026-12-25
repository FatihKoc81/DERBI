extends SceneTree
## Geliştirici aracı: vuruş (şut/pas) karelerini çizer (dışa aktarılmaz).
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
	var an := OS.get_environment("ANIM") if OS.get_environment("ANIM") != "" else "shot"
	var ks := [-1.0, 0.0, 0.06, 0.12, 0.25, 0.42, 0.6, 0.85]
	for i in 8:
		var m := PlayerModel.new()
		w.add_child(m)
		m.build({"hair_style": i % 5, "hair_color": 1, "skin": i % 6}, kits[i % 3], 0)
		m.position = Vector3(i * 1.4 - 4.9, 0, 0)
		m.rotation.y = -PI * 0.5
		if ks[i] < 0.0:
			m.windup = 1.0
			m.windup_pow = 1.0 if an == "shot" else 0.5
			m.windup_in = 0.0 if an == "shot" else 1.0
			m.pose("run", 0.0, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
		else:
			m.kick_wu = 1.0
			m.pose(an, ks[i] * PlayerModel.anim_length(an), 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	var views := [[Vector3(0, 1.4, 11), Vector3(0, 0.9, 0), "side"], [Vector3(-4, 2.0, 7), Vector3(0, 0.8, 0), "persp"]]
	for v in views:
		cam.look_at_from_position(v[0], v[1])
		for i in 6:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(dir + "/" + v[2] + ".png")
	quit(0)
