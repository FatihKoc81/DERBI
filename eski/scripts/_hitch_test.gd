extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): çizimli maçta ani kare uzamaları (shader derleme, yükleme). Vulkan ile çalıştır.
## N kare, Q kalite. Ortancanın 2.5 katından uzun kareleri durumla birlikte yazar.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 0
	gs.duration_idx = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	var tl := Time.get_ticks_usec()
	root.add_child(m)
	await process_frame
	print("yükleme %.0f ms" % ((Time.get_ticks_usec() - tl) / 1000.0))
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 4000
	var arr: Array = []
	var info: Array = []
	var prev := Time.get_ticks_usec()
	# GOL=kare: o karede gol attırır (sevinç yakın çekimi + tekrar): ilk golde takılma olup olmadığını ölçer
	var goal_at := int(OS.get_environment("GOL")) if OS.get_environment("GOL") != "" else -1
	var mon := [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
	var pc := []
	for i in N:
		if i == goal_at:
			m.skip_intro()
			m.state = "play"
			m.last_touch = m.teams[0][9]
			m.teams[0][9].position = Vector3(m.dir_of(0) * 44.0, 0, 4)
			m.ball.position = Vector3(m.dir_of(0) * (m.HX + 0.5), 0.5, 0.5)
			m._goal(0)
		await process_frame
		var now := Time.get_ticks_usec()
		arr.append(now - prev)
		if i % 500 == 0:
			print("kare ", i)
		var c := mon.map(func(q): return int(Performance.get_monitor(q)))
		info.append("%d %s/%s t=%.1f%s" % [i, m.state, m.restart_kind if m.state == "restart" else "", m.state_t, "" if c == pc else "  derleme (ağ, yüzey, çizim, uzman) %s → %s" % [pc, c]])
		pc = c
		prev = now
	var s := arr.duplicate()
	s.sort()
	var med: float = s[s.size() / 2]
	print("ortanca %.1f ms, %%99 %.1f ms, en kötü %.1f ms" % [med / 1000.0, s[int(s.size() * 0.99)] / 1000.0, s[s.size() - 1] / 1000.0])
	for i in arr.size():
		if arr[i] > med * 2.5 and arr[i] - med > 40000:
			print("TAKILMA %.0f ms  %s" % [arr[i] / 1000.0, info[i]])
	quit(0)
