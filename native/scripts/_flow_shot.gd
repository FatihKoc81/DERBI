extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): maç girişi (başlık), sonuç ekranı ve penaltı modu görüntüleri.

func _initialize() -> void:
	call_deferred("_run")

func _snap(name: String, frames := 8) -> void:
	for i in frames:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(name + ".png"))

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 1
	gs.match_title = "LİG  •  7. HAFTA"
	gs.comp = "league"
	gs.home_team = 2
	gs.away_team = 9
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await _snap("f_intro", 60)
	m.score = [2, 1]
	m.scorers = [{"team": 0, "name": "Emre Kaya", "minute": 23, "assist": "Can Demir"}, {"team": 1, "name": "Ozan Tekin", "minute": 51, "assist": ""}, {"team": 0, "name": "Barış Aydın", "minute": 88, "assist": ""}]
	m._finish()
	await _snap("f_result", 30)
	m.queue_free()
	await process_frame
	gs.comp = ""
	gs.match_title = "PENALTI ATIŞLARI"
	gs.match_kind = "penalties"
	var p: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(p)
	for i in 600:
		await process_frame
		if p.shootout and p.state == "restart" and p.state_t > 0.5:
			break
	await _snap("f_penmode", 2)
	quit(0)
