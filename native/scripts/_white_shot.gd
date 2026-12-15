extends SceneTree
## Geliştirici aracı: kamera kale önündeyken görüntü (dışa aktarılmaz). BX, BZ
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = 2
	gs.demo = true
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 300:
		await physics_frame
	var bx := float(OS.get_environment("BX"))
	var bz := float(OS.get_environment("BZ"))
	for i in 200:
		m.ball.position = Vector3(bx, 0.14, bz)
		m.ball.vel = Vector3.ZERO
		await physics_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/w_%d_%d.png" % [int(bx), int(bz)])
	quit(0)
