extends SceneTree
## Geliştirici aracı: devre arası paneli ekran görüntüsü.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	gs.quality = 2
	gs.demo = true
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 400:
		await physics_frame
	m.stats.shots = [5, 3]
	m.stats.on_target = [2, 1]
	m.stats.passes = [61, 44]
	m.call("_end_half")
	for i in 60:
		await physics_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "/half.png")
	quit(0)
