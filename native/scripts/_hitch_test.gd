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
	for i in N:
		await process_frame
		var now := Time.get_ticks_usec()
		arr.append(now - prev)
		if i % 500 == 0:
			print("kare ", i)
		info.append("%d %s/%s t=%.1f" % [i, m.state, m.restart_kind if m.state == "restart" else "", m.state_t])
		prev = now
	var s := arr.duplicate()
	s.sort()
	var med: float = s[s.size() / 2]
	print("ortanca %.1f ms, %%99 %.1f ms, en kötü %.1f ms" % [med / 1000.0, s[int(s.size() * 0.99)] / 1000.0, s[s.size() - 1] / 1000.0])
	for i in arr.size():
		if arr[i] > med * 2.5 and arr[i] - med > 40000:
			print("TAKILMA %.0f ms  %s" % [arr[i] / 1000.0, info[i]])
	quit(0)
