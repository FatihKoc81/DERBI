extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maçın kare başına işlemci süresi (başsız; çizim hariç).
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
	for i in 120:
		await physics_frame
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 3000
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var prev := t0
	var arr := []
	var vis := 0
	for i in N:
		await process_frame
		for pl in m.players:
			if pl.on_screen:
				vis += 1
		var now := Time.get_ticks_usec()
		arr.append(now - prev)
		if now - prev > 5000:
			print("spike %d: %.1f ms state %s screen_t %.2f" % [i, (now - prev) / 1000.0, m.state, m.screen_t])
		prev = now
	arr.sort()
	var tot := Time.get_ticks_usec() - t0
	print("EKRANDA oyuncu ort. %.1f / %d" % [float(vis) / N, m.players.size()])
	print("CPU: kare başına ort. %.2f ms, %%95 %.2f ms, en kötü %.2f ms" % [tot / 1000.0 / N, arr[int(N * 0.95)] / 1000.0, arr[N - 1] / 1000.0])
	print("Performance: physics %.2f ms, process %.2f ms" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	quit(0)
