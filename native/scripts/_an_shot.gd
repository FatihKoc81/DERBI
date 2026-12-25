extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): duran top ve hava anları: serbest vuruş, penaltı, taç, kale vuruşu, kaleci önü. SHOT_DIR, TOD, YAG
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 1
	gs.camera_mode = 0
	gs.time_of_day = int(OS.get_environment("TOD"))
	gs.weather = int(OS.get_environment("YAG"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	seed(5)
	for i in 5:
		await physics_frame
	m.skip_intro()
	m.hud.touch_root.visible = false
	for i in 200:
		await physics_frame
	var gx: float = m.opp_goal(0).x
	var d: float = m.dir_of(0)
	var n := 0
	for e in [["goal_kick", 1, Vector3(gx - d * 5.5, 0, 5.0), 30], ["free_kick", 0, Vector3(gx - d * 23.0, 0, -6.0), 70], ["penalty", 0, Vector3(gx - d * 11.0, 0, 0), 60], ["throw_in", 0, Vector3(gx - d * 30.0, 0, m.HZ), 60], ["throw_in", 1, Vector3(0, 0, -m.HZ), 40], ["kickoff", 0, Vector3.ZERO, 50]]:
		m.state = "play"
		m.game_time = 900.0
		m._begin_restart(e[0], e[1], e[2])
		for i in int(e[3]):
			await physics_frame
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%d.png" % [dir, n])
		n += 1
	quit(0)
