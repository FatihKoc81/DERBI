extends SceneTree
## 3 dakikalık yapay zekâ maçları. Aynı kurulumla karşılaştırmak için sürümler arası tohumlar sabit.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 0
	gs.demo = true
	gs.difficulty = 1
	gs.duration_idx = 0
	gs.auto_quality = false
	gs.match_kind = "friendly"
	gs.local_two = false
	gs.commentary_voice = false
	var s := int(OS.get_environment("SEED"))
	seed(s)
	gs.weather = s % 2
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.rng.seed = s + 543
	for i in 5: await physics_frame
	m.skip_intro()
	var frames := 0
	var live := 0
	var offs := 0
	var total := 0
	var crowded := 0
	var breaks := 0
	var n := 0
	var old := ""
	var last_team := -1
	while m.state != "fulltime" and frames < 26000:
		await physics_frame
		frames += 1
		if m.state != old and m.state == "restart": breaks += 1
		old = m.state
		if m.state != "play" or m.holder == null: continue
		live += 1
		if m.holder.team != last_team:
			n += 1
			last_team = m.holder.team
		if frames%5 != 0 or m.holder.role == "GK": continue
		var line := maxf(0,maxf(m.rel_x(last_team,m.ball.position.x),m.second_last_defender_x(1-last_team)))+0.4
		for p in m.teams[last_team]:
			if p==m.holder or p.role=="GK": continue
			total += 1
			if m.rel_x(last_team,p.position.x) > line: offs += 1
			if m.dist2d(p.position,m.holder.position)<4: crowded += 1
	var st: Dictionary = m.stats
	print("BALANCE ",JSON.stringify({"seed":s,"weather":gs.weather,"state":m.state,"goals":m.score,"shots":st.shots,"on":st.on_target,"passes":st.passes,"ok":st.completed,"saves":st.saves,"crowd":crowded,"offs":offs,"samples":total,"possessions":n,"live":live,"breaks":breaks,"frames":frames}))
	var ok: bool = m.state=="fulltime"
	m.queue_free()
	await process_frame
	for i in 16:
		OS.delay_msec(16)
		await process_frame
	quit(0 if ok else 1)
