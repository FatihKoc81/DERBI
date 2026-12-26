extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): pas seçimi düşünme süresi (sabit konumda tekrar ölçüm).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 1
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	for i in 400:
		await physics_frame
	m.set_physics_process(false)
	var R := RandomNumberGenerator.new()
	R.seed = 7
	for pl in m.players:
		pl.position = Vector3(R.randf_range(-45, 45), 0, R.randf_range(-30, 30))
		pl.vel = Vector3(R.randf_range(-6, 6), 0, R.randf_range(-6, 6))
		pl.facing = R.randf_range(-PI, PI)
		pl.stamina = 0.8
		pl.energy = 0.9
		pl.stance = 0
		pl.run_t = 0.0
		pl.wants_ball = false
	m.holder = null
	for kind in ["through_ball", "pass_ball", "lob"]:
		var t0 := Time.get_ticks_usec()
		var calls := 0
		var sig := 0.0
		for rep in 5:
			for tm in 2:
				for p in m.teams[tm]:
					m.ball.position = Vector3(p.position.x, 0.11, p.position.z)
					var r: Dictionary = m._choose_pass(p, Vector3(m.dir_of(tm), 0, 0), kind, false, 0.4)
					calls += 1
					if not r.is_empty():
						sig += float(r.plan.risk) + r.plan.point.x
		print("%s: %.3f ms / seçim  imza %.4f" % [kind, (Time.get_ticks_usec() - t0) / 1000.0 / calls, sig])
	quit()
