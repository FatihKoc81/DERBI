extends SceneTree
var n := 0
func _initialize(): call_deferred("_run")
func _run():
	var gs = root.get_node("GameState")
	var menu = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.forma_ctl[0].draw.connect(func(): n += 1; print("çizildi: ", gs.home_team, " kahraman ", menu.kahraman_id))
	for step in ["teams","forma","teams","+","forma","plan","teams","+","plan"]:
		if step == "+": menu.home_card["next"].emit_signal("pressed")
		else: menu.show_page(step)
		for i in 4: await process_frame
		print(step, " ev ", gs.home_team, " kahraman ", menu.kahraman_id)
	quit()
