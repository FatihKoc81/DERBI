extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): 3.0 yayın sunumu — tören (havadan + göz hizası), TV YAYINI kamerası,
## korner yakın çekimi, gol sevinci yakın çekimi. SHOT_DIR, TOD, Q
func _initialize() -> void:
	call_deferred("_run")
func _snap(dir: String, n: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.demo = true
	gs.camera_mode = 0
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var shots := {60: "intro_aerial", 230: "intro_aerial2", 330: "dolly_a", 450: "dolly_b", 520: "dolly_c", 700: "tv_a", 1100: "tv_b", 1500: "tv_c"}
	for i in 1520:
		await physics_frame
		if shots.has(i):
			await _snap(dir, shots[i])
	# korner
	m._begin_restart("corner", 0, Vector3(m.dir_of(0) * m.HX, 0, m.HZ))
	for i in 40:
		await physics_frame
	await _snap(dir, "corner")
	for i in 150:
		await physics_frame
	await _snap(dir, "after_corner")
	# gol
	m.state = "play"
	m.last_touch = m.teams[0][9]
	m.ball.position = Vector3(m.dir_of(0) * (m.HX + 0.5), 0.5, 0.5)
	m._goal(0)
	for i in 110:
		await physics_frame
	await _snap(dir, "goal_a")
	for i in 60:
		await physics_frame
	await _snap(dir, "goal_b")
	quit(0)
