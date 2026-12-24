extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maç sırasında kare başına çizim çağrısı, üçgen ve nesne sayısı (Vulkan ile çalıştır).
## Q ortam değişkeni kaliteyi seçer (0 düşük, 1 orta, 2 yüksek).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await process_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	for i in 90:
		await process_frame
	var dc := 0.0
	var pr := 0.0
	var ob := 0.0
	var dmax := 0
	var n := 0
	var vp := root.get_viewport().get_viewport_rid()
	for i in 240:
		await process_frame
		var d := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var p := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var o := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		var sd := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if d == 0:
			continue
		dc += d + sd
		pr += p
		ob += o
		dmax = maxi(dmax, d + sd)
		n += 1
		if i % 60 == 0:
			print("kare %d: çizim %d (gölge %d), üçgen %d, nesne %d, durum %s" % [i, d, sd, p, o, m.state])
	n = maxi(n, 1)
	print("GPU Q%d: ort. çizim çağrısı %.0f (en çok %d), üçgen %.0f, nesne %.0f" % [gs.quality, dc / n, dmax, pr / n, ob / n])
	quit(0)
