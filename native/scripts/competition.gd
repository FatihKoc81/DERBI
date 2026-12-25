class_name Competition
## Lig (seçilen kulübün kendi ligi; 12 ve daha az kulüpte çift devre) ve kupa (aynı ülkeden 16 ya da 8 kulüp, tek maç eleme) durumu.
## Diğer maçlar güç farkına göre Poisson dağılımıyla simüle edilir; puan tablosu ve gol krallığı tutulur.

const CUP_ROUNDS := ["SON 16", "ÇEYREK FİNAL", "YARI FİNAL", "FİNAL"]

static var _ovr := {}
static var _sq := {}

static func rating(i: int) -> float:
	if not _ovr.has(i):
		_ovr[i] = float(Teams.team_overall(i))
	return _ovr[i]

static func squad(i: int) -> Array:
	if not _sq.has(i):
		_sq[i] = Teams.squad(i)
	return _sq[i]

static func _poisson(rng: RandomNumberGenerator, lam: float) -> int:
	var l := exp(-lam)
	var k := 0
	var p := rng.randf()
	while p > l and k < 9:
		k += 1
		p *= rng.randf()
	return k

## Hızlı maç: {"score": [ev, dep], "scorers": [[taraf 0/1, ad], ...]}
static func sim_match(rng: RandomNumberGenerator, h: int, a: int, neutral := false) -> Dictionary:
	var d := rating(h) - rating(a)
	var adv := 0.0 if neutral else 0.18
	var lh := clampf(1.35 + d * 0.075 + adv, 0.22, 3.6)
	var la := clampf(1.12 - d * 0.075, 0.2, 3.3)
	var g := [_poisson(rng, lh), _poisson(rng, la)]
	var scorers := []
	for t in 2:
		for k in g[t]:
			scorers.append([t, pick_scorer(rng, h if t == 0 else a)])
	return {"score": g, "scorers": scorers, "lam": [lh, la]}

static func pick_scorer(rng: RandomNumberGenerator, team: int) -> String:
	var sq := squad(team)
	var w: Array[float] = []
	var total := 0.0
	for k in 11:
		var p: Dictionary = sq[k]
		var rw := 0.0
		match str(p.role):
			"FWD": rw = 6.0
			"MID": rw = 2.2
			"DEF": rw = 0.5
		var x := rw * pow(float(p.stats.shooting) / 70.0, 2.0)
		w.append(x)
		total += x
	var r := rng.randf() * total
	for k in 11:
		r -= w[k]
		if r <= 0.0:
			return str(sq[k].name)
	return str(sq[10].name)

## Penaltı atışları sonucu (eşit olamaz).
static func sim_pens(rng: RandomNumberGenerator) -> Array:
	var a := 0
	var b := 0
	for k in 5:
		a += int(rng.randf() < 0.76)
		b += int(rng.randf() < 0.76)
	while a == b:
		a += int(rng.randf() < 0.72)
		b += int(rng.randf() < 0.72)
	return [a, b]

# ---------------------------------------------------------------- lig
static func league_new(team: int, season := 1) -> Dictionary:
	var arr: Array = (Ligler.lig_of(team).takimlar as Array).duplicate()
	var n := arr.size()
	arr.shuffle()
	var rounds := []
	for r in n - 1:
		var games := []
		for i in n / 2:
			var x: int = arr[i]
			var y: int = arr[n - 1 - i]
			var flip := (r % 2 == 1) if i == 0 else ((r + i) % 2 == 1)
			games.append([y, x] if flip else [x, y])
		rounds.append(games)
		arr.insert(1, arr.pop_back())
	if n <= 12:                         # küçük liglerde rövanş
		for r in n - 1:
			rounds.append((rounds[r] as Array).map(func(g: Array) -> Array: return [g[1], g[0]]))
	var results := []
	for r in rounds.size():
		results.append([])
	return {"team": team, "season": season, "week": 0, "fixtures": rounds, "results": results, "scorers": {}, "done": false, "last": {}}

## Lig bilgisi: [kulüp sayısı, hafta sayısı]
static func league_info(team: int) -> Array:
	var n: int = (Ligler.lig_of(team).takimlar as Array).size()
	return [n, (n - 1) * (2 if n <= 12 else 1)]

## Ligdeki / kupadaki kulüpler (eski kayıtlarda da fikstürden okunur)
static func takimlar(ilk_tur: Array) -> Array:
	var out := []
	for g: Array in ilk_tur:
		out.append(int(g[0]))
		out.append(int(g[1]))
	return out

static func league_weeks(st: Dictionary) -> int:
	return (st.fixtures as Array).size()

## Kullanıcının bu haftaki maçı: {"round", "idx", "home", "away"}; sezon bittiyse boş.
static func league_user_game(st: Dictionary) -> Dictionary:
	if st.is_empty() or st.done:
		return {}
	var w: int = st.week
	var games: Array = st.fixtures[w]
	for i in games.size():
		var g: Array = games[i]
		if int(g[0]) == int(st.team) or int(g[1]) == int(st.team):
			return {"round": w, "idx": i, "home": int(g[0]), "away": int(g[1])}
	return {}

## Haftayı tamamlar: kullanıcının sonucu (user_score boşsa o da simüle edilir), diğer maçlar simüle edilir.
static func league_play_week(st: Dictionary, user_score: Array = [], user_scorers: Array = []) -> void:
	if st.done:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var w: int = st.week
	var games: Array = st.fixtures[w]
	var res := []
	for i in games.size():
		var g: Array = games[i]
		var mine := int(g[0]) == int(st.team) or int(g[1]) == int(st.team)
		if mine and not user_score.is_empty():
			res.append([int(user_score[0]), int(user_score[1])])
			_add_scorers(st, g, user_scorers)
		else:
			var m := sim_match(rng, int(g[0]), int(g[1]))
			res.append(m.score)
			_add_scorers(st, g, m.scorers)
		if mine:
			st.last = {"home": int(g[0]), "away": int(g[1]), "score": res[i].duplicate(), "week": w}
	st.results[w] = res
	st.week = w + 1
	if int(st.week) >= league_weeks(st):
		st.done = true

static func _add_scorers(st: Dictionary, g: Array, list: Array) -> void:
	for s in list:
		var nm := str(s[1])
		if nm.ends_with("(k.k.)"):
			continue
		var key := "%d|%s" % [int(g[int(s[0])]), nm]
		st.scorers[key] = int(st.scorers.get(key, 0)) + 1

## Puan tablosu: [{team, o, g, b, m, ag, yg, p, form}] sıralı (puan, averaj, atılan gol, ad).
static func table(st: Dictionary) -> Array:
	var rows := {}
	for i: int in ([] if st.is_empty() else takimlar(st.fixtures[0])):
		rows[i] = {"team": i, "o": 0, "g": 0, "b": 0, "m": 0, "ag": 0, "yg": 0, "p": 0, "form": []}
	if st.is_empty():
		return rows.values()
	for w in (st.results as Array).size():
		var res: Array = st.results[w]
		for i in res.size():
			var g: Array = st.fixtures[w][i]
			var sc: Array = res[i]
			for side in 2:
				var r: Dictionary = rows[int(g[side])]
				var f := int(sc[side])
				var a := int(sc[1 - side])
				r.o += 1
				r.ag += f
				r.yg += a
				if f > a:
					r.g += 1
					r.p += 3
					r.form.append("G")
				elif f == a:
					r.b += 1
					r.p += 1
					r.form.append("B")
				else:
					r.m += 1
					r.form.append("M")
	var arr: Array = rows.values()
	arr.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x.p != y.p:
			return x.p > y.p
		var dx: int = x.ag - x.yg
		var dy: int = y.ag - y.yg
		if dx != dy:
			return dx > dy
		if x.ag != y.ag:
			return x.ag > y.ag
		return str(Teams.get_team(x.team).name) < str(Teams.get_team(y.team).name))
	return arr

static func position_of(st: Dictionary, team: int) -> int:
	var t := table(st)
	for i in t.size():
		if int(t[i].team) == team:
			return i + 1
	return 0

## Gol krallığı: [[ad, takım, gol], ...] çoktan aza.
static func top_scorers(st: Dictionary, n := 8) -> Array:
	var arr := []
	if st.is_empty():
		return arr
	for key: String in st.scorers:
		var parts := key.split("|", true, 1)
		arr.append([parts[1], int(parts[0]), int(st.scorers[key])])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] if a[2] != b[2] else str(a[0]) < str(b[0]))
	return arr.slice(0, n)

## Lig haberleri: en çok 4 kısa Türkçe haber metni.
static func league_news(st: Dictionary) -> Array:
	if st.is_empty() or (int(st.get("week", 0)) <= 0 and not bool(st.get("done", false))):
		return ["Sezon başlıyor, ilk maç haftası seni bekliyor."]
	var news := []
	var tbl := table(st)
	var me := int(st.get("team", -1))
	# a) Kullanıcının takımının serisi
	for r: Dictionary in tbl:
		if int(r.team) == me:
			var form: Array = r.get("form", [])
			var win_s := 0
			var loss_s := 0
			var unb_s := 0
			for i in range(form.size() - 1, -1, -1):
				if str(form[i]) == "G":
					win_s += 1
				else:
					break
			for i in range(form.size() - 1, -1, -1):
				if str(form[i]) == "M":
					loss_s += 1
				else:
					break
			for i in range(form.size() - 1, -1, -1):
				if str(form[i]) != "M":
					unb_s += 1
				else:
					break
			var my_name := str(Teams.get_team(me).name)
			if win_s >= 3:
				news.append("%s son %d maçını kazandı." % [my_name, win_s])
			elif loss_s >= 3:
				news.append("%s son %d maçını kaybetti." % [my_name, loss_s])
			elif unb_s >= 3:
				news.append("%s son %d maçtır yenilmiyor." % [my_name, unb_s])
			break
	# b) Lider ve ikinciyle puan farkı
	if tbl.size() >= 2 and int(tbl[0].o) > 0:
		var l_name := str(Teams.get_team(int(tbl[0].team)).name)
		var pts := int(tbl[0].p)
		var diff := pts - int(tbl[1].p)
		if bool(st.get("done", false)):      # sezon bitti: lider değil şampiyon
			news.append("%s %d puanla şampiyon oldu." % [l_name, pts])
		elif diff > 0:
			news.append("%s %d puanla lider, fark %d." % [l_name, pts, diff])
		else:
			news.append("%s %d puanla averajla lider." % [l_name, pts])
	# c) Gol krallığında ilk sıra
	var ts := top_scorers(st, 1)
	if not ts.is_empty():
		var e: Array = ts[0]
		var t_name := str(Teams.get_team(int(e[1])).name)
		news.append("Gol krallığında %s (%s) %d golle zirvede." % [str(e[0]), t_name, int(e[2])])
	# d) Geçen haftanın en farklı galibiyeti
	var last_w := int(st.get("week", 0)) - 1
	var results: Array = st.get("results", [])
	var fixtures: Array = st.get("fixtures", [])
	if last_w >= 0 and last_w < results.size() and last_w < fixtures.size():
		var res: Array = results[last_w]
		var games: Array = fixtures[last_w]
		var best_diff := 0
		var best_idx := -1
		for i in mini(res.size(), games.size()):
			var sc: Array = res[i]
			var d := absi(int(sc[0]) - int(sc[1]))
			if d > best_diff:
				best_diff = d
				best_idx = i
		if best_idx >= 0:
			var bg: Array = games[best_idx]
			var bsc: Array = res[best_idx]
			var hn := str(Teams.get_team(int(bg[0])).name)
			var an := str(Teams.get_team(int(bg[1])).name)
			news.append("%d. haftanın en farklı galibiyeti: %s %d-%d %s." % [last_w + 1, hn, int(bsc[0]), int(bsc[1]), an])
	# e) Sıradaki rakip ve ligdeki sırası
	if not bool(st.get("done", false)):
		var g := league_user_game(st)
		if not g.is_empty():
			var opp := int(g.away) if int(g.home) == me else int(g.home)
			var opp_pos := position_of(st, opp)
			if opp_pos > 0:
				news.append("Sıradaki rakip %d. sıradaki %s." % [opp_pos, str(Teams.get_team(opp).name)])
	return news.slice(0, 4)

# ---------------------------------------------------------------- kupa
## Kupaya katılanlar: kulübün ülkesinin en güçlü 16 kulübü (ülkede 16 kulüp yoksa 8), kullanıcının kulübü hep içinde.
static func cup_teams(team: int) -> Array:
	var havuz := []
	for l: int in Ligler.ulkeler[int(Ligler.lig_of(team).ulke)].ligler:
		havuz.append_array(Ligler.ligler[l].takimlar)
	var n := 16 if havuz.size() >= 16 else 8
	havuz.erase(team)
	havuz.sort_custom(func(a: int, b: int) -> bool:
		var ra := int(Teams.list()[a].rating)
		var rb := int(Teams.list()[b].rating)
		return ra > rb if ra != rb else a < b)
	var out := [team]
	out.append_array(havuz.slice(0, n - 1))
	return out

## Turun adı eşleşme sayısından bulunur (8 kulüplük kupa çeyrek finalle başlar).
static func cup_first(st: Dictionary) -> int:
	return clampi(4 - int(round(log(float((st.rounds[0] as Array).size() * 2)) / log(2.0))), 0, CUP_ROUNDS.size() - 1)

static func cup_new(team: int) -> Dictionary:
	var arr := cup_teams(team)
	arr.shuffle()
	var ties := []
	for i in arr.size() / 2:
		ties.append([arr[i * 2], arr[i * 2 + 1]])
	return {"team": team, "round": 0, "rounds": [ties], "results": [], "alive": true, "champion": -1, "done": false, "last": {}}

static func cup_round_name(st: Dictionary) -> String:
	return CUP_ROUNDS[clampi(int(st.round) + cup_first(st), 0, CUP_ROUNDS.size() - 1)]

static func cup_user_tie(st: Dictionary) -> Dictionary:
	if st.is_empty() or st.done or not st.alive:
		return {}
	var ties: Array = st.rounds[st.round]
	for i in ties.size():
		var t: Array = ties[i]
		if int(t[0]) == int(st.team) or int(t[1]) == int(st.team):
			return {"round": int(st.round), "idx": i, "home": int(t[0]), "away": int(t[1])}
	return {}

## Turu oynatır. user_res: {"score": [ev, dep], "pens": [] / [ev, dep]}; boşsa kullanıcının maçı da simüle edilir.
static func cup_play_round(st: Dictionary, user_res: Dictionary = {}) -> void:
	if st.done:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ties: Array = st.rounds[st.round]
	var final := ties.size() == 1
	var res := []
	var winners := []
	for i in ties.size():
		var t: Array = ties[i]
		var mine := int(t[0]) == int(st.team) or int(t[1]) == int(st.team)
		var sc: Array
		var pens: Array = []
		var et := false
		if mine and st.alive and not user_res.is_empty():
			sc = [int(user_res.score[0]), int(user_res.score[1])]
			pens = user_res.get("pens", [])
			et = bool(user_res.get("et", false))
		else:
			var m := sim_match(rng, int(t[0]), int(t[1]), final)
			sc = m.score
			if sc[0] == sc[1]:
				et = true
				sc[0] += _poisson(rng, m.lam[0] / 3.0)
				sc[1] += _poisson(rng, m.lam[1] / 3.0)
				if sc[0] == sc[1]:
					pens = sim_pens(rng)
		var w: int = int(t[0]) if (sc[0] > sc[1] or (sc[0] == sc[1] and not pens.is_empty() and pens[0] > pens[1])) else int(t[1])
		res.append({"score": sc, "pens": pens, "winner": w, "et": et})
		winners.append(w)
		if mine and st.alive:
			st.last = {"home": int(t[0]), "away": int(t[1]), "score": sc.duplicate(), "pens": pens.duplicate(), "round": int(st.round)}
			if w != int(st.team):
				st.alive = false
	st.results.append(res)
	if winners.size() == 1:
		st.champion = winners[0]
		st.done = true
		return
	var next := []
	for i in range(0, winners.size(), 2):
		next.append([winners[i], winners[i + 1]])
	st.rounds.append(next)
	st.round = int(st.round) + 1

## Kullanıcı elendiyse kalan turları simüle eder.
static func cup_finish(st: Dictionary) -> void:
	var guard := 0
	while not st.done and guard < 8:
		cup_play_round(st)
		guard += 1

# ---------------------------------------------------------------- kayıt
## Kayıtta takımlar sırayla durur; sıra liste değişince kayabileceği için yanına kulüp anahtarları yazılır.
static func anahtarlar(st: Dictionary) -> Dictionary:
	var out := {}
	if st.is_empty():
		return out
	for i: int in takimlar((st.fixtures if st.has("fixtures") else st.rounds)[0]):
		out[i] = Ligler.anahtar(i)
	return out

## Kayıtlı lig ya da kupayı bugünkü takım sırasına çevirir. Anahtarı olmayan eski kayıt aynen kalır (yalnız 16 uydurma kulüp vardı).
## Kulüplerden biri artık yoksa boş döner.
static func esle(st: Dictionary, anahtar: Dictionary) -> Dictionary:
	if st.is_empty():
		return st
	var m := {}
	var ayni := true
	for i: int in takimlar((st.fixtures if st.has("fixtures") else st.rounds)[0]):
		var y := Ligler.bul(str(anahtar[i])) if anahtar.has(i) else (i if i < 16 else -1)
		if y < 0:
			return {}
		m[i] = y
		ayni = ayni and y == i
	if ayni:
		return st
	st.team = m[int(st.team)]
	for tur: Array in (st.fixtures if st.has("fixtures") else st.rounds):
		for g: Array in tur:
			g[0] = m[int(g[0])]
			g[1] = m[int(g[1])]
	if not (st.last as Dictionary).is_empty():
		st.last.home = m[int(st.last.home)]
		st.last.away = m[int(st.last.away)]
	if st.has("scorers"):
		var sc := {}
		for key: String in st.scorers:
			var pr := key.split("|", true, 1)
			sc["%d|%s" % [m[int(pr[0])], pr[1]]] = st.scorers[key]
		st.scorers = sc
	if st.has("champion"):
		if int(st.champion) >= 0:
			st.champion = m[int(st.champion)]
		for tur: Array in st.results:
			for r: Dictionary in tur:
				r.winner = m[int(r.winner)]
	return st
