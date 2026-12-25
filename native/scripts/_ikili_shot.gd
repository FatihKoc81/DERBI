extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): omuz omuza mücadele, yayın açısından yakınlaştırılmış kareler. SHOT_DIR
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
	for i in 40:
		await physics_frame
	m.hud.visible = false
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 24
	var p = m.teams[0][9]
	var o = m.teams[1][2]
	var n := 0
	for sahne in 3:
		m.state = "play"
		m.state_t = 5.0
		m.game_time = 600.0
		p.position = Vector3(-8, 0, 0)
		p.facing = PI / 2
		p.vel = Vector3(5, 0, 0)
		o.position = [Vector3(-7.6, 0, 1.0), Vector3(-5.0, 0, 0.2), Vector3(-9.0, 0, -0.6)][sahne]
		o.facing = PI / 2 if sahne != 1 else -PI / 2
		o.vel = Vector3(5, 0, 0) if sahne != 1 else Vector3.ZERO
		m.ball.position = p.position + Vector3(0.6, 0.14, 0)
		m._gain(p)
		m.controlled = p
		for i in 64:
			m.hud.touch_stick = Vector2(1, 0) if sahne != 2 else Vector2(0.1, 0.0)
			for q in m.players:
				if q != p and q != o:
					q.position = Vector3(-46, 0, -30 + q.get_index() % 30)
			o.tackle_cd = 1.0
			await physics_frame
			cam.current = true
			cam.position = p.position + Vector3(0, 4.0, 9.5)
			cam.look_at(p.position + Vector3(0.2, 0.75, 0))
			if i % 16 == 15:
				await process_frame
				await process_frame
				root.get_viewport().get_texture().get_image().save_png("%s/%d.png" % [dir, n])
				n += 1
	quit(0)
