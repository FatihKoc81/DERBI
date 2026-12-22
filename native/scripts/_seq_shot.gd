extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maç boyunca belirli aralıklarla ekran görüntüsü (oyuncu gözüyle hata aramak için).
## N görüntü, STEP kare arayla. HUMAN=1 insan takımlı (dokunmatik tuşlar görünür).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = OS.get_environment("HUMAN") != "1"
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await process_frame
	m.skip_intro()
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 8
	var step := int(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 400
	for k in n:
		for f in step:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("seq_%02d.png" % k))
		print("seq %d state %s" % [k, m.state])
	quit()
