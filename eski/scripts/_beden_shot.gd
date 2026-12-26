extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): menü ışığında iki oyuncu, boydan ve yüzden yakın. SHOT_DIR, EV, DEP (kulüp anahtarı), YAKIN=1 yalnız yüz
func _initialize() -> void:
	call_deferred("_run")
func _snap(n: String) -> void:
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(n + ".png"))
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 2
	var ev := OS.get_environment("EV") if OS.get_environment("EV") != "" else "TR/Galatasaray"
	var dep := OS.get_environment("DEP") if OS.get_environment("DEP") != "" else "TR/Fenerbahçe"
	gs.home_team = Ligler.bul(ev)
	gs.away_team = Ligler.bul(dep)
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.show_page("teams")
	for g in menu.find_children("*", "GeometryInstance3D", true, false):      # hız için stadyum çizilmez, ışık aynı kalır
		if not menu.hero_root.is_ancestor_of(g):
			g.visible = false
	for i in 6:
		await process_frame
	menu.set_process(false)
	menu.ui.visible = false
	for l in menu.yan_yazi:
		l.visible = false
	for i in 2:
		var fb: Node3D = menu.kahraman[i]
		var f: Vector3 = fb.global_transform.basis.z
		var h: float = fb.model.scale.y
		for a in [["boy", 0.95, 7.0, 17.0], ["ust", 1.42, 4.2, 11.5], ["yuz", 1.67, 2.9, 7.2]]:
			menu.cam.fov = a[3]
			menu.cam.look_at_from_position(fb.global_position + Vector3(0, a[1] * h + 0.03, 0) + f * a[2], fb.global_position + Vector3(0, a[1] * h, 0))
			menu.sahne_perde.global_transform = Transform3D(menu.cam.global_transform.basis, menu.cam.global_position - menu.cam.global_transform.basis.z * 8.9)
			await _snap("%s_%d" % [a[0], i])
	quit(0)
