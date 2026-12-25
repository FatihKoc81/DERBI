extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): korner kamerası ve nişan çizgisi (yakın ve uzak köşe), ardından yayın kamerası. SHOT_DIR
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 1
	gs.camera_mode = 0
	gs.time_of_day = 2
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
	var n := 0
	for z in [1.0, -1.0]:
		m.state = "play"
		m.game_time = 900.0
		m._begin_restart("corner", 0, Vector3(m.opp_goal(0).x - m.dir_of(0) * 0.3, 0, z * (m.HZ - 0.3)))
		for i in 100:
			m.hud.touch_stick = Vector2(0.25, 0.0) if i > 80 else Vector2.ZERO
			await physics_frame
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%d.png" % [dir, n])
		n += 1
		Input.action_press("lob")
		await physics_frame
		await physics_frame
		Input.action_release("lob")
		for i in 45:
			await physics_frame
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%d.png" % [dir, n])
		n += 1
		print("KOSE durum ", m.state, " top ", m.ball.position, " hedef ", m.kose_hedef, " alıcı ", m.pass_target)
	quit(0)
