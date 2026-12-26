extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): N tam CPU maçı oynatır, denge sayılarını yazar (çalımın top kaybına etkisi, şut, pas).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 3
	for k in N:
		gs.demo = true
		gs.quality = 0
		gs.duration_idx = 0
		var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
		root.add_child(m)
		if OS.get_environment("HR") != "":
			m.time_rate = m.HALF_GAME / float(OS.get_environment("HR"))
		var fr := 0
		var devir := 0
		var son := -1
		var canli := 0
		while m.state != "fulltime" and fr < 40000:
			await physics_frame
			fr += 1
			if m.state == "play":
				canli += 1
				if m.holder != null and m.holder.team != son:
					devir += 1
					son = m.holder.team
			if m.state in ["intro", "replay"] and m.state_t > 1.0:
				Input.action_press("pass_ball")
			else:
				Input.action_release("pass_ball")
		var ok := 0
		var tot := 0
		for q in m.players:
			tot += q.ms.pas
			ok += q.ms.pas_ok
		print("MAC skor %d-%d şut %d isabet %d pas %d/%d faul %d korner %d kare %d devir %d oyun %.1f dk" % [m.score[0], m.score[1], m.stats.shots[0] + m.stats.shots[1], m.stats.on_target[0] + m.stats.on_target[1], ok, tot, m.stats.fouls[0] + m.stats.fouls[1], m.stats.corners[0] + m.stats.corners[1], fr, devir, canli / 3600.0])
		m.queue_free()
		await process_frame
	quit(0)
