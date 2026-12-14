extends SceneTree
## Geliştirici aracı: gece/gündüz maç görüntüsü (dışa aktarılmaz). TOD=0/1/2
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = 2
	gs.demo = true
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 2
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m.hud.visible = false
	for i in 420:
		await physics_frame
		if i == 400:
			await process_frame
			root.get_viewport().get_texture().get_image().save_png(dir + "/real_%s_wide.png" % gs.time_of_day)
	m.cam_mode = 2
	for i in 90:
		await physics_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/real_%s_close.png" % gs.time_of_day)
	quit(0)
