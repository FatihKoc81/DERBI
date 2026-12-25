extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): topun akışı ölçümü. CPU maçında ekranda görünen topun yolu: sıçrama (hızıyla açıklanmayan yer
## değiştirme), oyuncunun çevresinde ip gibi dönme, vuruşta bakış ile çıkış yönü farkı, topun gövdeden geçişi, pas karşılamada ani duruş.
## SN=saniye, TOH=tohum
func _initialize() -> void:
	call_deferred("_run")
func _gor(b) -> Vector3:
	return b.position + b.mesh.position      # ekranda çizilen yer
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var toh := int(OS.get_environment("TOH")) if OS.get_environment("TOH") != "" else 11
	m.rng.seed = toh
	seed(toh)
	await physics_frame
	m.skip_intro()
	var sure := int(OS.get_environment("SN")) if OS.get_environment("SN") != "" else 200
	var pv := Vector3.INF
	var ph = null
	var plv := Vector3.ZERO
	var pvv := Vector3.ZERO
	var atla := []
	var ivme := []
	var vurus := []
	var ters := 0
	var govde := 0
	var karsi := []
	var oyun := 0
	var iz := []         # sürmede (açı, uzaklık)
	var dok_n := 0
	var uzak_kir := 0
	var orbit := 0
	var surme := 0
	for i in sure * 60:
		await physics_frame
		var b = m.ball
		var v := _gor(b)
		if m.state != "play":
			pv = Vector3.INF
			ph = null
			iz.clear()
			continue
		oyun += 1
		if pv != Vector3.INF:
			var d := v - pv
			var hiz: Vector3 = b.vel
			var fark := (Vector3(d.x, 0, d.z) - Vector3(hiz.x, 0, hiz.z) / 60.0).length()
			var vv := Vector3(d.x, 0, d.z) * 60.0
			var beklenen: float = maxf(Vector3(hiz.x, 0, hiz.z).length(), plv.length()) / 60.0
			if Vector3(d.x, 0, d.z).length() > 0.13 + beklenen * 1.35 or absf(d.y) > 0.25 + maxf(absf(hiz.y), 6.0) / 60.0:
				atla.append(d.length())
				if OS.get_environment("YAZ") == "1":
					print("AT %.2f y %.2f beklenen %.2f | %s -> %s | kaleci %s | çalım %s" % [Vector3(d.x, 0, d.z).length(), d.y, beklenen, ph.pname if ph else "-", m.holder.pname if m.holder else "-", m.holder.role if m.holder else "", m.holder.anim if m.holder else ""])
			var kir := rad_to_deg(Vector3(d.x, 0, d.z).angle_to(pvv)) if d.length() > 0.02 and pvv.length() > 1.2 else 0.0
			if m.holder != null and ph == m.holder and ph.role != "GK" and kir > 25.0:
				var rr: Vector3 = pv - ph.position
				rr.y = 0.0
				dok_n += 1
				if rr.length() > 0.95:
					uzak_kir += 1
			if ph != m.holder:
				if ph != null and m.holder == null and m.ball.position.y < 0.5:
					var k: Vector3 = Vector3(b.vel.x, 0, b.vel.z).normalized()
					var a: float = rad_to_deg(ph.forward().angle_to(k))
					vurus.append(a)
					if a > 80.0:
						ters += 1
					var rel: Vector3 = pv - ph.position
					rel.y = 0.0
					if rel.length() > 0.2 and rel.normalized().dot(k) < -0.3:
						govde += 1
				elif ph == null and m.holder != null and m.holder.role != "GK":
					karsi.append(plv.length() - vv.length())
				iz.clear()
			pvv = vv
		if m.holder != null and m.holder.role != "GK" and m.holder.skill_dur <= 0.0 and m.holder.shield_t <= 0.0:
			var r: Vector3 = v - m.holder.position
			r.y = 0.0
			surme += 1
			iz.append([atan2(r.x, r.z), r.length()])
			if iz.size() > 30:
				iz.pop_front()
				var top := 0.0
				var mn := 9.0
				var mx := 0.0
				for q in range(1, iz.size()):
					top += wrapf(iz[q][0] - iz[q - 1][0], -PI, PI)
					mn = minf(mn, iz[q][1])
					mx = maxf(mx, iz[q][1])
				if absf(top) > deg_to_rad(60.0) and mx - mn < 0.22:
					orbit += 1
		else:
			iz.clear()
		pv = v
		ph = m.holder
		plv = Vector3(b.vel.x, 0, b.vel.z)
	var dk := oyun / 3600.0
	atla.sort()
	vurus.sort()
	print("AKIS oyun %.1f dk | sıçrama %.1f/dk (en büyük %.2f m) | vuruş %d, bakıştan sapma ortanca %.0f°, 80° üstü %%%.0f, gövdeden geçen %%%.0f | sürmede ip gibi dönme %%%.1f, ayak yetişmezken yön kırma %d/%d" % [dk, atla.size() / dk, atla[-1] if atla.size() > 0 else 0.0, vurus.size(), vurus[vurus.size() / 2], 100.0 * ters / vurus.size(), 100.0 * govde / vurus.size(), 100.0 * orbit / maxi(surme, 1), uzak_kir, dok_n])
	var tot := 0
	var ok := 0
	for q in m.players:
		tot += q.ms.pas
		ok += q.ms.pas_ok
	print("DENGE skor %d-%d şut %d isabet %d pas %d/%d" % [m.score[0], m.score[1], m.stats.shots[0] + m.stats.shots[1], m.stats.on_target[0] + m.stats.on_target[1], ok, tot])
	quit(0)
