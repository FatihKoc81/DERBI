extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): tören çekimleri. SHOT_DIR, Q, TOD, HOME_T, AN="2 5 8" (saniyeler)
func _initialize() -> void:
	call_deferred("_run")
func _e(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(_e("Q", "2"))
	gs.time_of_day = int(_e("TOD", "2"))
	gs.weather = int(_e("HAVA", "0"))
	gs.home_team = int(_e("HOME_T", "0"))
	gs.away_team = int(_e("AWAY_T", "1"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	for i in 5:
		await process_frame
	for a in _e("AN", "2 5 8.2 11.5 14.4").split(" "):
		m.state_t = float(a) - 0.12
		for i in 7:
			await physics_frame
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/toren_%s.png" % [OS.get_environment("SHOT_DIR"), a.replace(".", "_")])
	quit(0)
