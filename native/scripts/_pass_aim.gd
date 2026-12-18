extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): insan pası isabeti. Gerçek maç anlarında top sahibinin her takım
## arkadaşına analog tam onun yönüne itilir; pasın o arkadaşa gidip gitmediği sayılır (açı ayrımına göre).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	m.skip_intro()
	var N := int(OS.get_environment("FRAMES")) if OS.get_environment("FRAMES") != "" else 12000
	var buckets := {"<10°": [0, 0], "10-20°": [0, 0], "20-35°": [0, 0], ">35°": [0, 0]}
	var tot := [0, 0]
	var wrong_kind := {}
	for f in N:
		await physics_frame
		if f % 90 != 0 or m.state != "play" or m.holder == null or m.holder.role == "GK":
			continue
		var p = m.holder
		var save: int = m.human_team
		m.human_team = p.team
		for q in m.teams[p.team]:
			if q == p:
				continue
			var dq: float = m.dist2d(q.position, p.position)
			if dq < 6.0 or dq > 35.0:
				continue
			var aim: Vector3 = m.flat(q.position - p.position).normalized()
			# en yakın açıdaki başka arkadaş
			var sep := 180.0
			for r in m.teams[p.team]:
				if r == p or r == q:
					continue
				var dr: float = m.dist2d(r.position, p.position)
				if dr < 3.0 or dr > 60.0:
					continue
				sep = minf(sep, rad_to_deg(absf(aim.signed_angle_to(m.flat(r.position - p.position), Vector3.UP))))
			var pick: Dictionary = m._choose_pass(p, aim, "pass_ball", true, 0.3)
			if pick.is_empty():
				pick = m._choose_pass(p, aim, "pass_ball", false, 0.3)
			var ok: bool = not pick.is_empty() and pick.q == q
			var key := "<10°" if sep < 10.0 else ("10-20°" if sep < 20.0 else ("20-35°" if sep < 35.0 else ">35°"))
			buckets[key][0] += 1
			buckets[key][1] += int(ok)
			tot[0] += 1
			tot[1] += int(ok)
			if not ok and sep >= 20.0 and not pick.is_empty():
				var r = pick.q
				var why := "ileri" if m.rel_x(p.team, r.position.x) > m.rel_x(p.team, q.position.x) + 3.0 else "diğer"
				if m.dist2d(r.position, p.position) < dq - 5.0: why += "+yakın"
				elif m.dist2d(r.position, p.position) > dq + 5.0: why += "+uzak"
				wrong_kind[why] = wrong_kind.get(why, 0) + 1
		m.human_team = save
	for k in buckets:
		var b: Array = buckets[k]
		print("PAS YÖN %s: %d/%d doğru (%.0f%%)" % [k, b[1], b[0], 100.0 * b[1] / maxf(b[0], 1)])
	print("PAS YÖN toplam: %d/%d (%.0f%%), ayrık hedefte yanlış seçim: %s" % [tot[1], tot[0], 100.0 * tot[1] / maxf(tot[0], 1), str(wrong_kind)])
	quit(0)
