extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): top ayaktan ~1 m açılmışken analog çevrilir; önce/sonra filmi için aynı sahneler.
## Turuncu noktalar topun ekranda görünen yeri (saniyede 20). Sahne süreleri iki sürümde de aynıdır.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	seed(5)
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 1
	gs.time_of_day = 2 if "time_of_day" in gs else 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await physics_frame
	m.skip_intro()
	for i in 5:
		await physics_frame
	m.hud.visible = false
	if "referee" in m and m.referee != null:
		m.referee.visible = false
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 34
	var nokta := SphereMesh.new()
	nokta.radius = 0.055
	nokta.height = 0.11
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(1.0, 0.55, 0.1)
	nokta.material = mt
	var p = m.teams[0][9]
	var noktalar := []
	for sahne in [["kos", 90.0, 1.0], ["kos", 90.0, 0.4], ["depar", 180.0, 1.0], ["depar", 180.0, 0.4], ["depar", -100.0, 1.0], ["depar", -100.0, 0.4]]:
		for n in noktalar:
			n.queue_free()
		noktalar.clear()
		m.state = "play"
		m.state_t = 5.0
		m.pass_target = null
		m.kick_lock = 0.0
		m.game_time = 600.0
		p.position = Vector3(-10, 0, 0)
		p.vel = Vector3.ZERO
		p.facing = PI / 2
		p.anim = "run"
		p.stun = 0.0
		p.stamina = 1.0
		m.ball.position = Vector3(-9.5, 0.14, 0)
		m.ball.vel = Vector3.ZERO
		if m.ball.has_method("sifirla"):
			m.ball.sifirla()
		m._gain(p)
		m.controlled = p
		cam.current = true
		var odak := Vector3(-9, 0, 0)
		var yeni: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(sahne[1]))
		var don := -1
		if sahne[0] == "depar":
			Input.action_press("sprint")
		var i := 0
		while i < 200:
			var uz := Vector2(m.ball.position.x - p.position.x, m.ball.position.z - p.position.z).length()
			if don < 0 and i >= 60 and (uz > (1.0 if sahne[0] == "depar" else 0.75) or i >= 120):
				don = i
			if don < 0 and i < 55 and sahne[2] < 1.0:
				Engine.time_scale = 1.0
			else:
				Engine.time_scale = sahne[2]
			var yon: Vector3 = Vector3.RIGHT if don < 0 else yeni
			m.hud.touch_stick = Vector2(yon.x, yon.z)
			for q in m.players:
				if q != p:
					q.position = Vector3(-48, 0, -30 + q.get_index() % 30)
					q.vel = Vector3.ZERO
			await physics_frame
			i += 1
			odak = odak.lerp(p.position, 0.06)
			cam.position = odak + Vector3(0, 5.2, 9.5)
			cam.look_at(odak + Vector3(0, 0.5, 0))
			if i > 40 and i % 3 == 0:
				var b := MeshInstance3D.new()
				b.mesh = nokta
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.add_child(b)
				b.global_position = Vector3(m.ball.position.x + m.ball.mesh.position.x, 0.06, m.ball.position.z + m.ball.mesh.position.z)
				noktalar.append(b)
		Input.action_release("sprint")
		Engine.time_scale = 1.0
	quit(0)
