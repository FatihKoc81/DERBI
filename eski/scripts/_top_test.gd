extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): top gerçekten yere basıyor mu? CPU maçında topun altının yerden yüksekliği, top sürmede yana kayma,
## uzun topta sekme yükseklikleri ve falso sapması. HAVA=1 yağmur, SN=saniye
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 1
	gs.weather = int(OS.get_environment("HAVA"))
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 11
	seed(11)
	await physics_frame
	m.skip_intro()
	var n := 0
	var havada := 0
	var enb := 0.0
	var yan := []
	var donus := []
	var pos := Vector3.ZERO
	var od := Vector3.ZERO
	var adim := 0
	var ters := 0
	var sure := int(OS.get_environment("SN")) if OS.get_environment("SN") != "" else 120
	for i in sure * 60:
		await physics_frame
		var b = m.ball
		if m.state != "play" or m.holder == null or m.holder.role == "GK" or m.holder.anim == "rainbow":
			pos = b.position
			continue
		var alt: float = b.position.y + b.mesh.position.y - b.R * b.mesh.scale.x
		n += 1
		if alt > 0.03:
			havada += 1
		enb = maxf(enb, alt)
		var d: Vector3 = b.position - pos
		d.y = 0.0
		pos = b.position
		if d.length() < 0.5 and m.holder.vel.length() > 3.0 and not m.holder.in_skill():
			var fw: Vector3 = Vector3(m.holder.vel.x, 0, m.holder.vel.z).normalized()
			var ln: float = d.dot(fw.cross(Vector3.UP)) * 60.0
			yan.append(absf(ln))
			if od != Vector3.ZERO and signf(ln) != signf(od.x) and absf(ln) > 0.4 and absf(od.x) > 0.4:
				ters += 1
			od = Vector3(ln, 0, 0)
			adim += 1
	yan.sort()
	print("ayakta %d kare: yerden kopuk %.1f%%, en yüksek %.2f m; koşarken yana kayma ortanca %.2f, %%95 %.2f m/s, yön değiştirme %.2f/sn" % [n, 100.0 * havada / maxi(n, 1), enb, yan[yan.size() / 2], yan[int(yan.size() * 0.95)], ters * 60.0 / maxi(adim, 1)])
	# uzun top: sekmeler
	var B: Node3D = Ball.new()
	root.add_child(B)
	B.position = Vector3(0, 0.14, 0)
	B.vel = Vector3(16, 9, 0)
	var tepe := []
	var y := 0.0
	var son := 0.0
	var t := 0.0
	var dur := 0.0
	while t < 12.0:
		B.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if B.bounced > 0.0:
			tepe.append(snappedf(y - 0.14, 0.01))
			y = 0.0
			B.bounced = 0.0
		y = maxf(y, B.position.y)
		if B.vel.length() < 0.05 and dur == 0.0:
			dur = t
	print("uzun top: sekme tepeleri ", tepe, " m, gidiş %.1f m, duruş %.1f sn" % [B.position.x, dur])
	quit(0)
