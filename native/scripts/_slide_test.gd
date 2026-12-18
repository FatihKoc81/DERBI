extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): koşu döngüsünde ayak kayması. Yere basan ayağın (en alçak ayak) yere göre hızı.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var m := PlayerModel.new()
	w.add_child(m)
	m.build({"hair_style": 0, "hair_color": 1, "skin": 0}, {"shirt": Color(1,0,0), "shirt2": Color(1,1,1), "pattern": 0, "trim": Color(1,1,1), "shorts": Color(1,1,1), "socks": Color(1,0,0)}, 0)
	await process_frame
	var sk: Skeleton3D = m.skel
	for spd in [1.5, 3.0, 4.5, 6.0, 7.5, 9.0]:
		var rate: float = (4.6 + 0.75 * spd) if spd > 0.3 else 2.2
		var dt := 1.0 / 240.0
		var ph := 0.0
		var prev := [Vector3.ZERO, Vector3.ZERO]
		var slip := 0.0
		var n := 0
		var ymin := 9.0
		var fwd := Vector3.ZERO
		var samples := []
		for i in 480:
			ph += dt * rate
			m.pose("run", 0.0, ph, spd, 1.0, Vector2.ZERO, Vector2(0, spd), Vector2.ZERO, 0)
			var fl: Vector3 = sk.global_transform * sk.get_bone_global_pose(PlayerModel.B_FOOT_L).origin
			var fr: Vector3 = sk.global_transform * sk.get_bone_global_pose(PlayerModel.B_FOOT_R).origin
			samples.append([fl, fr])
		# ileri ekseni: modelin baktığı yön
		fwd = (m.global_transform.basis * Vector3(0, 0, 1)).normalized()
		for s in samples:
			ymin = minf(ymin, minf(s[0].y, s[1].y))
		for i in range(1, samples.size()):
			for k in 2:
				var a: Vector3 = samples[i - 1][k]
				var b: Vector3 = samples[i][k]
				if b.y < ymin + 0.03:
					# yere göre hız = yerel hız + ileri koşu hızı
					var lv: Vector3 = (b - a) / dt
					var gv: Vector3 = lv + fwd * spd
					slip += Vector2(gv.x, gv.z).length()
					n += 1
		var slip2 := 0.0
		var n2 := 0
		for i in range(1, samples.size()):
			for k in 2:
				var a: Vector3 = samples[i - 1][k]
				var b: Vector3 = samples[i][k]
				if b.y < ymin + 0.03:
					var gv: Vector3 = (b - a) / dt - fwd * spd
					slip2 += Vector2(gv.x, gv.z).length()
					n2 += 1
		var fmin := 9.0
		var fmax := -9.0
		var lvs := 0.0
		for i in range(1, samples.size()):
			var b0: Vector3 = samples[i][0]
			fmin = minf(fmin, b0.dot(fwd))
			fmax = maxf(fmax, b0.dot(fwd))
			for k in 2:
				var a2: Vector3 = samples[i - 1][k]
				var b2: Vector3 = samples[i][k]
				if b2.y < ymin + 0.03:
					lvs += (b2 - a2).dot(fwd) / dt
		print("  ayak ileri-geri genlik %.2f m, temas anında yerel ileri hız %.2f (gereken %.2f), devir %.2f sn" % [fmax - fmin, lvs / maxf(n, 1), -spd, TAU / rate])
		var ls := 0.0
		var ln := 0
		var lsa := 0.0
		for i in range(1, samples.size()):
			var k3 := 0 if (samples[i][0] as Vector3).y < (samples[i][1] as Vector3).y else 1
			var a3: Vector3 = samples[i - 1][k3]
			var b3: Vector3 = samples[i][k3]
			var g3: Vector3 = (b3 - a3) / dt + fwd * spd
			lsa += Vector2(g3.x, g3.z).length()
			if b3.y < ymin + 0.04:
				ls += Vector2(g3.x, g3.z).length()
				ln += 1
		var ts := 0.0
		var tn := 0
		for i in range(1, samples.size()):
			for k in 2:
				var a4: Vector3 = samples[i - 1][k]
				var b4: Vector3 = samples[i][k]
				if b4.y < ymin + 0.02:
					var g4: Vector3 = (b4 - a4) / dt + fwd * spd
					ts += Vector2(g4.x, g4.z).length()
					tn += 1
		print("  YERE DEĞEN AYAK (<2 cm): %d%% kare·ayak, kayma %.2f m/s" % [100 * tn / samples.size(), ts / maxf(tn, 1)])
		print("  ALT AYAK: yerdeyken (%d%% kare) kayma %.2f m/s, her an ort. %.2f m/s" % [100 * ln / samples.size(), ls / maxf(ln, 1), lsa / samples.size()])
		print("hız %.1f: temas %d%%, kayma +ileri %.2f m/s, -ileri %.2f m/s" % [spd, 100 * n / (2 * samples.size()), slip / maxf(n, 1), slip2 / maxf(n2, 1)])
	quit(0)
