extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 0
	gs.duration_idx = 0
	seed(453)
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.rng.seed = 456
	for i in 5: await physics_frame
	m.skip_intro()
	var data := []
	var path := OS.get_environment("AIM_DATA")
	if OS.get_environment("RECORD") == "1":
		for frame in 15800:
			await physics_frame
			if frame % 48 or m.state != "play" or not m.holder or m.holder.role == "GK": continue
			var vals := []
			for p in m.players: vals.append([p.position, p.vel, p.wants_ball, p.run_t])
			data.append([m.players.find(m.holder),m.ball.position,m.attack_dir.duplicate(),vals])
		var wr := FileAccess.open(path,FileAccess.WRITE)
		wr.store_var(data)
		wr.close()
	else:
		data = FileAccess.open(path,FileAccess.READ).get_var()
	m.set_physics_process(false)
	m.set_process(false)
	var results := [[0,0],[0,0],[0,0]]
	var random := RandomNumberGenerator.new()
	random.seed = 987
	for snap in data:
		var p = m.players[snap[0]]
		m.human_team = p.team
		m.holder = p
		m.ball.position = snap[1]
		m.attack_dir = snap[2]
		m._line_frame = [-1,-1]
		for i in m.players.size():
			var x = m.players[i]
			var v = snap[3][i]
			x.position = v[0]
			x.vel = v[1]
			x.wants_ball = v[2]
			x.run_t = v[3]
		for q in m.teams[p.team]:
			if q==p: continue
			var d:float=m.dist2d(p.position,q.position)
			if d<6 or d>35: continue
			var aim:Vector3=m.flat(q.position-p.position).normalized()
			for j in 3:
				var va := aim.rotated(Vector3.UP,deg_to_rad(random.randf_range(-1,1)*float([0,4,9][j])))
				var pick:Dictionary=m._choose_pass(p,va,"pass_ball",true,0.3)
				results[j][0] += int(not pick.is_empty() and pick.q==q)
				results[j][1] += 1
	print("AIM REPLAY positions=",data.size()," 0,4,9 degrees=",results)
	m.queue_free()
	await process_frame
	for tick in 10:
		OS.delay_msec(16)
		await process_frame
	quit()
