extends SceneTree
## Geliştirme aracı: stadyumu farklı açılardan çeker (dışa aktarılmaz).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	var dir := OS.get_environment("SHOT_DIR")
	var tag := OS.get_environment("TAG")
	gs.quality = int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	gs.time_of_day = int(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 2
	gs.weather = 1 if OS.get_environment("RAIN") == "1" else 0
	gs.demo = true
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 400:
		await physics_frame
	m.set_physics_process(false)
	var cam: Camera3D = m.camera
	var views := [
		["wide", Vector3(0, 34, 72), Vector3(0, 0, 0), 55.0],
		["tv", Vector3(0, 21, 52), Vector3(-8, 0, 0), 38.0],
		["goal", Vector3(-46, 4, 14), Vector3(-56, 1.2, 0), 50.0],
		["corner", Vector3(40, 6, 30), Vector3(-10, 8, -30), 60.0],
		["stand", Vector3(20, 3, -20), Vector3(30, 12, -60), 65.0],
		["roof", Vector3(0, 70, 120), Vector3(0, 0, 0), 50.0],
	]
	for v in views:
		cam.position = v[1]
		cam.look_at(v[2], Vector3.UP)
		cam.fov = v[3]
		for i in 6:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, tag, v[0]])
	quit(0)
