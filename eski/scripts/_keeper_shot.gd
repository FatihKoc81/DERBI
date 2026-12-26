extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maç içinde kalecinin duruşu ve yönü (top kaleye yaklaşınca yakın çekim).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 1
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	var n := 0
	var wait := 0
	for i in 20000:
		await physics_frame
		wait -= 1
		if m.state != "play" or wait > 0:
			continue
		for tm in 2:
			var k = m.keeper_of(tm)
			if k == null or k.model.gk_ready < 0.9:
				continue
			var bp: Vector3 = m.ball.position
			m.set_physics_process(false)
			var to := Vector3(bp.x - k.position.x, 0, bp.z - k.position.z).normalized()
			var side := Vector3(-to.z, 0, to.x)
			m.camera.global_transform = Transform3D.IDENTITY.looking_at(Vector3.ZERO, Vector3.UP)
			var eye: Vector3 = k.position + to * 6.0 + side * 3.0 + Vector3(0, 2.2, 0)
			m.camera.look_at_from_position(eye, k.position + Vector3(0, 0.9, 0), Vector3.UP)
			m.camera.fov = 45.0
			for f in 3:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/gk_%d.png" % [dir, n])
			print("kare %d: kaleci-top yönü %.2f, hazır %.2f, top uzaklığı %.1f" % [n, k.forward().dot(to), k.model.gk_ready, Vector3(bp.x - k.position.x, 0, bp.z - k.position.z).length()])
			n += 1
			m.set_physics_process(true)
			wait = 400
			break
		if n >= 4:
			break
	quit()
