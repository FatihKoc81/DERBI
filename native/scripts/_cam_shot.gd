extends SceneTree
## Geliştirici aracı: maç kamerası görüntüsü (dışa aktarılmaz). TOD, Q
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.demo = OS.get_environment("HUMAN") == ""
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 520:
		await physics_frame
		if i == 300 or i == 500:
			m.hud.touch_root.visible = true
			await process_frame
			root.get_viewport().get_texture().get_image().save_png(dir + "/cam_%d.png" % i)
	paused = true
	m.hud._attacking = false
	for i in m.hud.TOUCH_DEFS.size():
		m.hud._btns[i].text = m.hud.TOUCH_DEFS[i][3]
		m.hud._btn_icons[i].queue_redraw()
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/cam_def.png")
	quit(0)
