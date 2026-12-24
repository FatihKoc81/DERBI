extends SceneTree
func _initialize(): call_deferred("_run")
func _run():
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.3,0.3,0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6,0.62,0.68); e.ambient_light_energy = 0.5
	if OS.get_environment("TM") == "1": e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 8.0
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8,0.6,0); sun.light_energy = 1.25; w.add_child(sun)
	for i in 5:
		var mi := MeshInstance3D.new(); mi.mesh = SphereMesh.new(); mi.mesh.radius = 0.2; mi.mesh.height = 0.4
		var m = StandardMaterial3D.new(); m.albedo_color = PlayerModel.SKINS[i]; m.roughness = 0.6; mi.material_override = m
		mi.position = Vector3(i*0.45-0.9,0.3,0); w.add_child(mi)
		var pm := PlayerModel.new(); w.add_child(pm); pm.build({"skin": i, "face": 1, "hair_style": 5, "beard": 0.0}, {"shirt": Color(0.75,0.05,0.08)}, 0); pm.position = Vector3(i*0.45-0.9,-2.0,0)
		print(i, " var ", pm.variant)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30; cam.look_at_from_position(Vector3(0,0,3.4), Vector3(0,0,0))
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/dbg%s.png" % OS.get_environment("TM")); quit()
