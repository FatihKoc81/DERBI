extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): insanlı maçta telefon dokunmatik arayüzü görüntüsü (DERBI_MOBILE=1 ile).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 1
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	m.skip_intro()
	m.hud.touch_root.visible = true
	for i in 1500:
		await physics_frame
		if i in [200, 700, 1400]:
			await process_frame
			root.get_viewport().get_texture().get_image().save_png(dir + "/touch_%d.png" % i)
	quit(0)
