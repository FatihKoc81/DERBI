extends "res://scripts/validate.gd"
## Geliştirici aracı (dışa aktarılmaz): savunma arkasına ve çaprazdan ara pas, dizilişi hafif oynatılmış N deneme; başarı ve süre.
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	var ht: int = m.human_team
	var d: float = m.dir_of(ht)
	var a: Footballer = m.teams[ht][6]
	var b: Footballer = m.teams[ht][9]
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var N := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 60
	for ad in ["düz", "çapraz", "sabit"]:
		var ok := 0
		var ts := 0.0
		var ofs := 0
		for k in N:
			var j := 0.0 if ad == "sabit" else 1.0
			var gz := r.randf_range(-2.0, 2.0) * j
			var hat := []
			for z in [-15.0, -5.0, 5.0, 15.0]:
				hat.append(Vector3(d * (14.0 + r.randf_range(-1.0, 1.0) * j), 0, z + gz))
			var qp := Vector3(d * 11.0, 0, -2.0 + r.randf_range(-2.0, 2.0) * j)
			var qv := Vector3(d * r.randf_range(6.0, 8.0), 0, 0) if j > 0.0 else Vector3(d * 8.0, 0, 0)
			if ad == "çapraz":
				qp.z += 7.0
				qv = Vector3(d * 6.0, 0, -4.5)
			var pp := Vector3(-d * 6.0, 0, r.randf_range(-3.0, 3.0) * j)
			_pass_setup(m, a, b, pp, qp, qv, hat)
			await physics_frame
			_pass_setup(m, a, b, pp, qp, qv, hat)
			m.charge = 0.5
			m._pass_to(a, b, "through_ball", 0.5)
			var s: Array = await _pass_watch(m, b, 300)
			if m.state == "restart" and m.restart_kind == "free_kick":
				ofs += 1
			if s[0]:
				ok += 1
				ts += s[1]
		print("ARAPAS %s %d/%d süre %.2f ofsayt %d" % [ad, ok, N, ts / maxf(ok, 1), ofs])
	quit(0)
