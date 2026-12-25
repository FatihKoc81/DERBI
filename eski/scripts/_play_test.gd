extends SceneTree
## Geliştirici aracı: oynanış ölçümü (insan şut isabeti, top kapma, top koruma, adam değiştirme)
func _initialize() -> void:
	call_deferred("_run")
func _prep(m: Node) -> void:
	m.state = "play"
	m.state_t = 10.0
	m.shot_live = false
	m.pass_target = null
	m.offside_flag = null
	m.kick_lock = 0.0
	m.adv = {}
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.human_side = 0
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 5:
		await physics_frame
	if m.has_method("skip_intro"):
		m.skip_intro()
	for i in 5:
		await physics_frame
	var ht: int = m.human_team
	var d: float = m.dir_of(ht)
	var fw = null
	var df = null
	for q in m.teams[ht]:
		if q.role == "FWD" and fw == null: fw = q
		if q.role == "DEF" and df == null: df = q
	var ofw = null
	var odf = null
	for q in m.teams[1 - ht]:
		if q.role == "FWD" and ofw == null: ofw = q
		if q.role == "DEF" and odf == null: odf = q
	# 1) Şut: hedef çerçeve oranı ve gol (kaleci var)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var on := 0
	var goals := 0
	var N := 80
	for k in N:
		_prep(m)
		var dist: float = [14.0, 18.0, 22.0, 26.0][k % 4]
		var zz: float = [0.0, 8.0, -10.0, 4.0][(k / 4) % 4]
		for o in m.teams[1 - ht]:
			if o.role != "GK":
				o.position = Vector3(-d * 40.0, 0, -30.0 + 3.0 * o.get_index())
				o.vel = Vector3.ZERO
		var gk = m.keeper_of(1 - ht)
		gk.position = m.opp_goal(ht) - Vector3(d * 1.0, 0, 0)
		gk.vel = Vector3.ZERO
		gk.anim = "run"
		gk.stun = 0.0
		fw.position = m.opp_goal(ht) - Vector3(d * dist, 0, -zz)
		fw.facing = atan2(d, 0.0)
		fw.vel = Vector3.ZERO
		fw.anim = "run"
		m.holder = fw
		m.ball.position = fw.position + fw.forward() * 0.45 + Vector3(0, 0.11, 0)
		m.ball.vel = Vector3.ZERO
		var stick: Vector3 = [Vector3.ZERO, Vector3(0, 0, 1), Vector3(0, 0, -1)][k % 3]
		var pw := rng.randf_range(0.3, 1.2)
		var o0: int = m.stats.on_target[ht]
		var g0: int = m.score[ht]
		m._shoot(fw, pw, stick, false, 1.0)
		for f in 120:
			await physics_frame
			if m.state != "play":
				break
		on += int(m.stats.on_target[ht] != o0)   # 3.30: isabet artık sonuca göre (gol ya da kurtarış)
		goals += int(m.score[ht] != g0)
		for f in 5:
			await physics_frame
	print("ŞUT: %d/%d çerçevede, %d gol" % [on, N, goals])
	# 2) İnsan ayakta müdahale (B) ve 3) YZ'nin insandan top alması
	_prep(m)
	var won := 0
	var lost := 0
	for k in 200:
		df.tackle_cd = 0.0; df.stun = 0.0; df.anim = "run"
		m.holder = ofw
		ofw.position = df.position + df.forward() * 1.4
		ofw.facing = df.facing + PI + rng.randf_range(-1.2, 1.2)
		m._try_tackle(df, false)
		if m.holder != ofw: won += 1
		odf.tackle_cd = 0.0; odf.stun = 0.0; odf.anim = "run"
		m.holder = fw
		fw.position = odf.position + odf.forward() * 1.4
		fw.facing = odf.facing + PI + rng.randf_range(-1.2, 1.2)
		m._try_tackle(odf, false)
		if m.holder != fw: lost += 1
		m.state = "play"; m.adv = {}
	print("KAPMA: insan %d/200 alır, YZ insandan %d/200 alır" % [won, lost])
	# 4) Adam değiştirme: rakip kalemize doğru sürüyor; biri topun 7 m gerisinde (bizim hücum yönünde), biri 9 m önünde (kalemize doğru)
	_prep(m)
	var a = null
	var b = null
	for q in m.teams[ht]:
		if q.role == "GK": continue
		if a == null: a = q
		elif b == null: b = q
		else: q.position = Vector3(d * 45.0, 0, 30.0)
	m.holder = ofw
	ofw.position = Vector3(0, 0, 5)
	ofw.vel = Vector3(-d * 6.0, 0, 0)
	m.ball.position = ofw.position + Vector3(-d * 0.45, 0.11, 0)
	a.position = ofw.position + Vector3(d * 7.0, 0, 0)    # topun arkası
	b.position = ofw.position + Vector3(-d * 9.0, 0, 3.0)  # topun önü (kale tarafı)
	m.controlled = null
	m._auto_switch(true)
	print("DEĞİŞTİR: %s" % ("önündeki (doğru)" if m.controlled == b else "arkadaki (yanlış)"))
	quit(0)
