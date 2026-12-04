extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = 2
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/menu.png")
	menu.get_node(".").call("show_page", "teams")
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/teams.png")
	menu.queue_free()
	gs.demo = true
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var shots := [120, 400, 1500]
	await process_frame
	m.hud.touch_root.visible = true
	for i in 1600:
		await physics_frame
		if i in shots:
			await process_frame
			root.get_viewport().get_texture().get_image().save_png(dir + "/match_%d.png" % i)
	m.cam_mode = 1
	for i in 120:
		await physics_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/close.png")
	quit(0)
