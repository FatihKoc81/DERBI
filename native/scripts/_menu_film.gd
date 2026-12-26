extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): takım, forma ve maç önizleme ekranlarının kısa filmi (--write-movie ile).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.time_of_day = 2
	gs.quality = 1
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.show_page("teams")
	if OS.get_environment("DURUS") == "1":      # 3.38: iki oyuncunun duruş değiştirmesi
		menu.t = 5.2
		for i in 150:
			await process_frame
		quit(0)
		return
	for i in 70:
		await process_frame
	menu.show_page("forma")
	for i in 75:
		if i in [25, 50]:
			menu._forma_degis(0, 1)
		await process_frame
	menu.plan_tab = "mac"
	menu.show_page("plan")
	for i in 60:
		await process_frame
	quit(0)
