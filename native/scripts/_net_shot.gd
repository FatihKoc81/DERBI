extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): kale ağı görüntüleri — yayın kamerası, yakın, kale arkası, gol anı, top/oyuncu ağın arkasında.
## SHOT_DIR, TOD=0/1/2, HAVA=0/1, Q=0/1/2, YON=1/-1 (hangi kale). Telefon görünümü: DERBI_MOBILE=1
var dir := ""
var cam: Camera3D
func e(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _initialize() -> void:
	call_deferred("_run")
func _snap(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [dir, n, ["gunduz", "aksam", "gece"][int(e("TOD", "0"))], "_yagmur" if e("HAVA", "0") == "1" else ""])
func _look(p: Vector3, l: Vector3, fov: float) -> void:
	cam.global_position = p
	cam.look_at(l)
	cam.fov = fov
	cam.make_current()
func _run() -> void:
	dir = e("SHOT_DIR", "/tmp")
	var s := float(e("YON", "1"))
	var gs = root.get_node("GameState")
	gs.quality = int(e("Q", "2"))
	gs.demo = true
	gs.camera_mode = 0
	gs.time_of_day = int(e("TOD", "0"))
	gs.weather = int(e("HAVA", "0"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	cam = Camera3D.new()
	root.add_child(cam)
	m.skip_intro()
	m.hud.visible = false
	for i in 60:
		await physics_frame
	# yayın kamerası kalede
	for i in 90:
		m.ball.position = Vector3(s * 46.0, 0.11, 4.0)
		m.ball.vel = Vector3.ZERO
		await physics_frame
	m.camera.make_current()
	await _snap("yayin")
	m.set_physics_process(false)
	m.set_process(false)
	# ağın arkasında oyuncu, içeride top
	var p: Node3D = m.teams[0][9]
	p.position = Vector3(s * (m.HX + 3.4), 0, -1.6)
	m.ball.position = Vector3(s * (m.HX + 1.5), 0.11, 0.9)
	_look(Vector3(s * (m.HX - 9.0), 1.7, 3.0), Vector3(s * m.HX, 1.2, 0), 50.0)
	await _snap("yakin")
	_look(Vector3(s * (m.HX - 1.0), 1.6, 0.6), Vector3(s * (m.HX + 2.2), 1.3, -0.9), 60.0)
	await _snap("cok_yakin")
	_look(Vector3(s * (m.HX + 6.0), 2.6, 5.0), Vector3(s * (m.HX - 4.0), 0.8, -1.0), 55.0)
	await _snap("kale_arkasi")
	_look(Vector3(s * (m.HX - 2.0), 1.6, 9.0), Vector3(s * (m.HX + 1.0), 1.2, 0), 45.0)
	await _snap("yan")
	# gol anı: top ağı şişirir
	p.position = Vector3(s * (m.HX - 8.0), 0, -4.0)
	m.ball.position = Vector3(s * (m.HX + 2.35), 1.5, 1.6)
	Stadium.net_hit(m.stadium_st, Vector3(s * (m.HX + Stadium.GOAL_D * 0.85), 1.5, 1.6), 0.55)
	Stadium.tick(m.stadium_st, 0.016)
	_look(Vector3(s * (m.HX - 5.0), 1.8, -2.5), Vector3(s * (m.HX + 1.5), 1.3, 0.6), 48.0)
	await _snap("gol")
	_look(Vector3(s * (m.HX - 3.0), 2.2, 7.5), Vector3(s * (m.HX + 1.6), 1.2, 0.8), 42.0)
	await _snap("gol_yan")
	quit(0)
