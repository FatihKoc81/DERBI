extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): yakın gövde ilk göründüğünde ışık doğru mu (kare kare). SHOT_DIR, TEK=1: tek ışık, ON=1: önceden hazırla
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 1
	gs.time_of_day = 2
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	if OS.get_environment("TEK") == "1":
		for l in m.find_children("*", "DirectionalLight3D", true, false):
			if not is_equal_approx(l.light_energy, 1.25):
				l.visible = false
	for i in (4 if OS.get_environment("BAS") != "" else 20):
		await process_frame
	m.state_t = float(OS.get_environment("BAS")) if OS.get_environment("BAS") != "" else 4.2
	var t0 := Time.get_ticks_msec()
	for i in (200 if OS.get_environment("BAS") != "" else 90):
		await process_frame
		var im: Image = root.get_viewport().get_texture().get_image()
		var c := im.get_region(Rect2i(100, 300, 700, 260))
		c.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		if i % 6 == 0 or m.state_t > 3.7 and m.state_t < 4.6:
			var r := im.get_region(Rect2i(100, 220, 700, 320))
			r.resize(350, 160)
			r.save_png("%s/i_%03d.png" % [OS.get_environment("SHOT_DIR"), i])
		if i % 5 == 0:
			print("kam %d  %d ms  spec %d draw %d surf %d" % [i, Time.get_ticks_msec() - t0, Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)])
	quit(0)
