class_name Teams
## Kulüpler: ilk 16'sı oyunun uydurma kulüpleri, ardından Ligler.gd'deki gerçek ligler (oyuncular uydurma, arma ve kadro oyunun kendi üretimi). Her kulübün iç saha ve deplasman forması,
## dizilişi, oyun anlayışı ve 18 kişilik kadrosu (11 + 7 yedek) vardır.
## Desen: 0 düz, 1 ince çizgi, 2 yatay şerit, 3 iki yarım, 4 çapraz kuşak, 5 göğüs bandı, 6 kalın çizgi, 7 V göğüs.

const STYLES := {"balanced": "Dengeli", "possession": "Topa sahip ol", "counter": "Kontra atak", "press": "Önde baskı", "wing": "Kanat oyunu"}

static func _k(shirt: Color, shirt2: Color, pattern: int, trim: Color, shorts: Color, socks: Color) -> Dictionary:
	return {"shirt": shirt, "shirt2": shirt2, "pattern": pattern, "trim": trim, "shorts": shorts, "socks": socks}

static var _list: Array = []

static func _build_list() -> Array:
	var W := Color(0.95, 0.95, 0.94)
	var B := Color(0.06, 0.06, 0.07)
	return [
		{"name": "Boğaziçi SK", "short": "BOĞ", "city": "İstanbul", "rating": 86, "formation": "4-3-3", "style": "possession",
			"home": _k(Color(0.05, 0.13, 0.42), Color(0.25, 0.85, 0.95), 5, Color(0.25, 0.85, 0.95), Color(0.04, 0.08, 0.25), Color(0.05, 0.13, 0.42)),
			"away": _k(W, Color(0.05, 0.13, 0.42), 7, Color(0.05, 0.13, 0.42), W, W)},
		{"name": "Başkent Gücü", "short": "BAŞ", "city": "Ankara", "rating": 84, "formation": "4-4-2", "style": "press",
			"home": _k(Color(0.72, 0.05, 0.07), B, 4, B, B, Color(0.72, 0.05, 0.07)),
			"away": _k(Color(0.1, 0.1, 0.11), Color(0.72, 0.05, 0.07), 5, Color(0.72, 0.05, 0.07), Color(0.1, 0.1, 0.11), Color(0.1, 0.1, 0.11))},
		{"name": "Ege Fırtınası", "short": "EGE", "city": "İzmir", "rating": 82, "formation": "4-2-3-1", "style": "wing",
			"home": _k(Color(0.06, 0.62, 0.68), W, 2, W, W, Color(0.06, 0.62, 0.68)),
			"away": _k(W, Color(0.06, 0.62, 0.68), 7, Color(0.06, 0.62, 0.68), Color(0.06, 0.62, 0.68), W)},
		{"name": "Karadeniz Dalgası", "short": "KAR", "city": "Rize", "rating": 80, "formation": "4-4-2", "style": "counter",
			"home": _k(Color(0.05, 0.45, 0.2), W, 7, W, W, Color(0.05, 0.45, 0.2)),
			"away": _k(W, Color(0.05, 0.45, 0.2), 4, Color(0.05, 0.45, 0.2), Color(0.05, 0.45, 0.2), W)},
		{"name": "Akdeniz Güneşi", "short": "AKD", "city": "Antalya", "rating": 79, "formation": "4-3-3", "style": "balanced",
			"home": _k(Color(0.98, 0.5, 0.06), Color(0.88, 0.42, 0.04), 1, Color(0.08, 0.1, 0.2), Color(0.08, 0.1, 0.2), Color(0.98, 0.5, 0.06)),
			"away": _k(Color(0.08, 0.1, 0.2), Color(0.98, 0.5, 0.06), 5, Color(0.98, 0.5, 0.06), Color(0.08, 0.1, 0.2), Color(0.08, 0.1, 0.2))},
		{"name": "Kapadokya Atlıları", "short": "KAP", "city": "Nevşehir", "rating": 78, "formation": "4-2-3-1", "style": "possession",
			"home": _k(Color(0.38, 0.12, 0.55), Color(0.95, 0.78, 0.25), 7, Color(0.95, 0.78, 0.25), Color(0.38, 0.12, 0.55), Color(0.95, 0.78, 0.25)),
			"away": _k(Color(0.95, 0.8, 0.3), Color(0.38, 0.12, 0.55), 4, Color(0.38, 0.12, 0.55), Color(0.95, 0.8, 0.3), Color(0.38, 0.12, 0.55))},
		{"name": "Trakya Yıldızı", "short": "TRA", "city": "Edirne", "rating": 77, "formation": "4-3-3", "style": "wing",
			"home": _k(W, Color(0.85, 0.08, 0.12), 5, Color(0.85, 0.08, 0.12), Color(0.85, 0.08, 0.12), W),
			"away": _k(Color(0.85, 0.08, 0.12), Color(0.95, 0.4, 0.4), 1, W, W, Color(0.85, 0.08, 0.12))},
		{"name": "Toros Kartalları", "short": "TOR", "city": "Mersin", "rating": 81, "formation": "4-4-2", "style": "counter",
			"home": _k(Color(0.1, 0.1, 0.11), Color(0.75, 0.76, 0.8), 7, Color(0.75, 0.76, 0.8), Color(0.1, 0.1, 0.11), Color(0.75, 0.76, 0.8)),
			"away": _k(Color(0.72, 0.73, 0.77), Color(0.1, 0.1, 0.11), 5, Color(0.1, 0.1, 0.11), Color(0.1, 0.1, 0.11), Color(0.72, 0.73, 0.77))},
		{"name": "Fırat Kaplanları", "short": "FIR", "city": "Elazığ", "rating": 76, "formation": "3-5-2", "style": "press",
			"home": _k(Color(0.95, 0.6, 0.08), B, 4, B, B, Color(0.95, 0.6, 0.08)),
			"away": _k(B, Color(0.95, 0.6, 0.08), 7, Color(0.95, 0.6, 0.08), B, B)},
		{"name": "Marmara Martıları", "short": "MAR", "city": "Bursa", "rating": 75, "formation": "4-1-4-1", "style": "possession",
			"home": _k(Color(0.45, 0.72, 0.95), W, 5, W, W, Color(0.45, 0.72, 0.95)),
			"away": _k(Color(0.07, 0.12, 0.3), Color(0.45, 0.72, 0.95), 7, Color(0.45, 0.72, 0.95), Color(0.07, 0.12, 0.3), Color(0.07, 0.12, 0.3))},
		{"name": "Erciyes Zirvesi", "short": "ERC", "city": "Kayseri", "rating": 74, "formation": "4-2-3-1", "style": "balanced",
			"home": _k(Color(0.45, 0.06, 0.12), W, 5, W, W, Color(0.45, 0.06, 0.12)),
			"away": _k(W, Color(0.45, 0.06, 0.12), 4, Color(0.45, 0.06, 0.12), W, Color(0.45, 0.06, 0.12))},
		{"name": "Kaçkar Kurtları", "short": "KAÇ", "city": "Artvin", "rating": 73, "formation": "5-3-2", "style": "counter",
			"home": _k(Color(0.34, 0.36, 0.4), Color(0.2, 0.21, 0.24), 3, Color(0.7, 0.95, 0.2), Color(0.2, 0.21, 0.24), Color(0.34, 0.36, 0.4)),
			"away": _k(Color(0.7, 0.95, 0.2), Color(0.2, 0.21, 0.24), 7, Color(0.2, 0.21, 0.24), Color(0.2, 0.21, 0.24), Color(0.7, 0.95, 0.2))},
		{"name": "Uludağ Ayıları", "short": "ULU", "city": "Bursa", "rating": 72, "formation": "4-4-2", "style": "balanced",
			"home": _k(Color(0.36, 0.22, 0.12), Color(0.93, 0.86, 0.7), 2, Color(0.93, 0.86, 0.7), Color(0.36, 0.22, 0.12), Color(0.36, 0.22, 0.12)),
			"away": _k(Color(0.93, 0.86, 0.7), Color(0.36, 0.22, 0.12), 5, Color(0.36, 0.22, 0.12), Color(0.93, 0.86, 0.7), Color(0.93, 0.86, 0.7))},
		{"name": "Bozkır Rüzgârı", "short": "BOZ", "city": "Konya", "rating": 71, "formation": "4-3-3", "style": "wing",
			"home": _k(Color(0.85, 0.68, 0.2), Color(0.1, 0.35, 0.2), 7, Color(0.1, 0.35, 0.2), Color(0.1, 0.35, 0.2), Color(0.85, 0.68, 0.2)),
			"away": _k(Color(0.1, 0.35, 0.2), Color(0.85, 0.68, 0.2), 5, Color(0.85, 0.68, 0.2), W, Color(0.1, 0.35, 0.2))},
		{"name": "Likya Korsanları", "short": "LİK", "city": "Muğla", "rating": 70, "formation": "4-1-4-1", "style": "press",
			"home": _k(Color(0.1, 0.25, 0.75), Color(0.95, 0.8, 0.25), 7, Color(0.95, 0.8, 0.25), W, Color(0.1, 0.25, 0.75)),
			"away": _k(W, Color(0.1, 0.25, 0.75), 5, Color(0.1, 0.25, 0.75), Color(0.1, 0.25, 0.75), W)},
		{"name": "Mezopotamya Ateşi", "short": "MEZ", "city": "Mardin", "rating": 72, "formation": "3-5-2", "style": "counter",
			"home": _k(Color(0.78, 0.1, 0.15), B, 2, B, B, Color(0.78, 0.1, 0.15)),
			"away": _k(W, Color(0.78, 0.1, 0.15), 7, Color(0.78, 0.1, 0.15), W, Color(0.78, 0.1, 0.15))},
	]

const FIRST := ["Emre", "Burak", "Kerem", "Arda", "Mert", "Ozan", "Deniz", "Barış", "Cem", "Tolga", "Umut", "Kaan", "Serkan", "Onur",
	"Yiğit", "Efe", "Selim", "Alp", "Berk", "Can", "Eren", "Hakan", "Koray", "Levent", "Murat", "Okan", "Sinan", "Tuna", "Volkan",
	"Yusuf", "Batuhan", "Doruk", "Ege", "Furkan", "Görkem", "Ilgaz", "Kutay", "Metehan", "Oğuz", "Poyraz", "Rüzgar", "Taylan",
	"Uğur", "Yağız", "Zafer", "Alper", "Bora", "Çağan", "Erkan", "Halil"]
const LAST := ["Aydın", "Kaya", "Demir", "Şahin", "Çelik", "Yıldız", "Öztürk", "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara",
	"Koç", "Kurt", "Özdemir", "Polat", "Erdem", "Güneş", "Akın", "Tekin", "Bulut", "Yalçın", "Ateş", "Bozkurt", "Uçar", "Keskin",
	"Tunç", "Sezer", "Ekinci", "Altun", "Bayram", "Coşkun", "Duman", "Eren", "Gök", "Işık", "Karaca", "Oral", "Soylu", "Turan",
	"Ünal", "Yavuz", "Zengin", "Akay", "Balcı", "Cengiz", "Dinç", "Er", "Kalkan"]

# Saldırı yönü +x için kendi yarı sahasında dizilim (metre). Sıra: kaleci, defans (soldan sağa), orta saha, forvet.
const FORMATIONS := {
	"4-3-3": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-24, -12), Vector2(-27, 0), Vector2(-24, 12), Vector2(-9, -22), Vector2(-5, 0), Vector2(-9, 22)],
	"4-4-2": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-22, -22), Vector2(-25, -7), Vector2(-25, 7), Vector2(-22, 22), Vector2(-6, -6), Vector2(-6, 6)],
	"4-2-3-1": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-29, -7), Vector2(-29, 7), Vector2(-15, -20), Vector2(-17, 0), Vector2(-15, 20), Vector2(-5, 0)],
	"3-5-2": [Vector2(-50, 0), Vector2(-39, -13), Vector2(-40, 0), Vector2(-39, 13), Vector2(-24, -27), Vector2(-28, -8), Vector2(-31, 0), Vector2(-28, 8), Vector2(-24, 27), Vector2(-6, -6), Vector2(-6, 6)],
	"4-1-4-1": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-31, 0), Vector2(-20, -22), Vector2(-22, -7), Vector2(-22, 7), Vector2(-20, 22), Vector2(-5, 0)],
	"5-3-2": [Vector2(-50, 0), Vector2(-33, -27), Vector2(-40, -12), Vector2(-41, 0), Vector2(-40, 12), Vector2(-33, 27), Vector2(-25, -11), Vector2(-27, 0), Vector2(-25, 11), Vector2(-7, -6), Vector2(-7, 6)],
}
const ROLES := {
	"4-3-3": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "FWD", "FWD", "FWD"],
	"4-4-2": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "FWD", "FWD"],
	"4-2-3-1": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "MID", "FWD"],
	"3-5-2": ["GK", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "MID", "FWD", "FWD"],
	"4-1-4-1": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "MID", "FWD"],
	"5-3-2": ["GK", "DEF", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "FWD", "FWD"],
}
const POS := {
	"4-3-3": ["KL", "SLB", "STP", "STP", "SĞB", "MO", "DOS", "MO", "SLK", "SNT", "SĞK"],
	"4-4-2": ["KL", "SLB", "STP", "STP", "SĞB", "SLO", "MO", "MO", "SĞO", "SNT", "SNT"],
	"4-2-3-1": ["KL", "SLB", "STP", "STP", "SĞB", "DOS", "DOS", "SLK", "OOS", "SĞK", "SNT"],
	"3-5-2": ["KL", "STP", "STP", "STP", "SLO", "MO", "DOS", "MO", "SĞO", "SNT", "SNT"],
	"4-1-4-1": ["KL", "SLB", "STP", "STP", "SĞB", "DOS", "SLO", "MO", "MO", "SĞO", "SNT"],
	"5-3-2": ["KL", "SLB", "STP", "STP", "STP", "SĞB", "MO", "DOS", "MO", "SNT", "SNT"],
}
const NUMBERS := {
	"4-3-3": [1, 3, 4, 5, 2, 8, 6, 10, 7, 9, 11],
	"4-4-2": [1, 3, 4, 5, 2, 11, 6, 8, 7, 9, 10],
	"4-2-3-1": [1, 3, 4, 5, 2, 6, 8, 11, 10, 7, 9],
	"3-5-2": [1, 4, 5, 6, 3, 8, 16, 10, 2, 9, 11],
	"4-1-4-1": [1, 3, 4, 5, 2, 6, 11, 8, 10, 7, 9],
	"5-3-2": [1, 3, 4, 5, 6, 2, 8, 16, 10, 9, 11],
}
const BENCH_ROLES := ["GK", "DEF", "DEF", "MID", "MID", "FWD", "FWD"]
const BENCH_POS := ["KL", "STP", "SĞB", "MO", "OOS", "SLK", "SNT"]
const BENCH_NUMBERS := [12, 13, 15, 14, 18, 17, 19]

static func count() -> int:
	return list().size()

static func list() -> Array:
	if _list.is_empty():
		_list = Ligler.kur(_build_list())
	return _list

## Takım sözlüğü; iç saha forması üst düzeyde (shirt, shirt2, pattern, trim, shorts, socks).
static func get_team(i: int) -> Dictionary:
	return kit_for(i, false)

## Kulüp adı büyük harfle: Türkçe i -> İ yalnız Türkiye ve Azerbaycan kulüplerinde (REAL MADRID, SİVASSPOR).
static func ad_buyuk(i: int) -> String:
	var t: Dictionary = list()[clampi(i, 0, count() - 1)]
	return buyuk(str(t.name), str(t.anahtar).get_slice("/", 0))

static func buyuk(ad: String, ulke: String) -> String:
	return (ad.replace("i", "İ") if ulke in ["TR", "AZ", "DRB", ""] else ad).to_upper()

static func kit_for(i: int, away: bool) -> Dictionary:
	var src: Dictionary = list()[clampi(i, 0, count() - 1)]
	var t := src.duplicate()
	var k: Dictionary = src.away if away else src.home
	for key in k:
		t[key] = k[key]
	t["index"] = clampi(i, 0, count() - 1)
	t["kit_away"] = away
	return t

## 3.36 forma seçimi: 0 iç saha, 1 deplasman, 2 üçüncü (kulübün iki formasına da en uzak düz renk, kendi kesiğiyle)
const FORMA_ADI := ["İç saha", "Deplasman", "Üçüncü"]
static func forma(i: int, n: int) -> Dictionary:
	if n < 2:
		return kit_for(i, n == 1)
	var h := kit_for(i, false)
	var a := kit_for(i, true)
	var best := Color.WHITE
	var bs := -INF
	for c: Color in [Color(0.93, 0.93, 0.9), Color(0.08, 0.09, 0.12), Color(0.98, 0.72, 0.1), Color(0.55, 0.12, 0.42), Color(0.1, 0.5, 0.42), Color(0.42, 0.66, 0.92), Color(0.9, 0.36, 0.2)]:
		var d := minf(color_dist(c, kit_look(h)), color_dist(c, kit_look(a))) + 0.02 * float((i * 3 + int(c.h * 9.0)) % 5)
		if d > bs:
			bs = d
			best = c
	var t := a.duplicate()
	t.shirt = best
	t.shirt2 = best.darkened(0.16) if best.v > 0.4 else best.lightened(0.14)
	t.pattern = 1
	t.trim = h.shirt if color_dist(best, h.shirt) > 0.4 else (h.shirt2 as Color)
	t.shorts = best
	t.socks = best
	t["kit_third"] = true
	return t

## Seçilen iki forma birbirine karışır mı (sahada takımlar ayırt edilemez)
static func forma_karisir(a: Dictionary, b: Dictionary) -> bool:
	return kit_distance(a, b) < 0.55

static func color_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() + absf(a.v - b.v) * 0.5

## Formanın uzaktan görünen ortalama rengi (desen payına göre ana ve ikinci renk karışımı).
static func kit_look(k: Dictionary) -> Color:
	var share: float = [0.0, 0.25, 0.5, 0.5, 0.15, 0.2, 0.45, 0.15][clampi(int(k.pattern), 0, 7)]
	return (k.shirt as Color).lerp(k.shirt2, share)

static func kit_distance(a: Dictionary, b: Dictionary) -> float:
	return color_dist(kit_look(a), kit_look(b)) + 0.3 * color_dist(a.shorts, b.shorts)

## Deplasman takımının giyeceği forma: iç saha; benziyorsa (ya da aynı kulüpse) dış saha;
## ikisi de ev sahibine benziyorsa ev sahibinden en uzak renkte düz üçüncü forma.
static func match_kit(home: int, away: int) -> Dictionary:
	var h: Dictionary = list()[home].home
	var src: Dictionary = list()[away]
	var dh := 0.0 if home == away else kit_distance(h, src.home)
	if dh >= 0.85:
		return kit_for(away, false)
	var da := kit_distance(h, src.away)
	if da >= 0.55 and da > dh:
		return kit_for(away, true)
	if dh >= 0.55:
		return kit_for(away, false)
	var t := kit_for(away, true)
	var best := Color.WHITE
	var bs := -1.0
	for c: Color in [Color(0.95, 0.95, 0.94), Color(0.98, 0.84, 0.14), Color(0.06, 0.08, 0.2), Color(0.42, 0.7, 0.95), Color(0.1, 0.1, 0.11), Color(0.3, 0.72, 0.32)]:
		var d := kit_distance(h, {"shirt": c, "shirt2": c, "pattern": 0, "shorts": c})
		if d > bs:
			bs = d
			best = c
	var trim := Color(0.06, 0.06, 0.08) if best.v > 0.6 else Color(0.95, 0.95, 0.94)
	t.shirt = best
	t.shirt2 = trim
	t.pattern = 5
	t.trim = trim
	t.shorts = best
	t.socks = best
	t["kit_third"] = true
	return t

static func away_needs_change(home: int, away: int) -> bool:
	return bool(match_kit(home, away).kit_away)

## İki takımın formasından en uzak kaleci rengi.
static func keeper_kit(team: Dictionary, other: Dictionary, avoid: Color = Color(-1, -1, -1)) -> Dictionary:
	var opts := [Color(0.15, 0.75, 0.25), Color(0.95, 0.85, 0.15), Color(0.98, 0.45, 0.1), Color(0.55, 0.2, 0.75),
		Color(0.35, 0.37, 0.4), Color(0.95, 0.35, 0.65), Color(0.1, 0.1, 0.12), Color(0.2, 0.85, 0.85)]
	var best: Color = opts[0]
	var bs := -1.0
	for c: Color in opts:
		var s := minf(color_dist(c, team.shirt), color_dist(c, other.shirt))
		s = minf(s, color_dist(c, team.get("shorts", Color.BLACK)) + 0.25)
		if avoid.r >= 0.0:
			s = minf(s, color_dist(c, avoid) + 0.1)
		if s > bs:
			bs = s
			best = c
	return {"shirt": best, "shirt2": best.darkened(0.25), "pattern": 0, "trim": Color(0.05, 0.05, 0.05) if best.v > 0.5 else Color(0.92, 0.92, 0.92),
		"shorts": best.darkened(0.45), "socks": best, "gloves": Color(0.95, 0.95, 0.92) if best.v < 0.7 else Color(0.1, 0.1, 0.12)}

static func overall(role: String, st: Dictionary) -> int:
	var w: Dictionary
	match role:
		"GK": w = {"keeping": 0.8, "passing": 0.1, "physical": 0.1}
		"DEF": w = {"defending": 0.45, "physical": 0.2, "pace": 0.15, "passing": 0.15, "dribbling": 0.05}
		"MID": w = {"passing": 0.35, "dribbling": 0.2, "defending": 0.15, "shooting": 0.1, "pace": 0.1, "physical": 0.1}
		_: w = {"shooting": 0.4, "pace": 0.2, "dribbling": 0.25, "physical": 0.1, "passing": 0.05}
	var s := 0.0
	for k in w:
		s += float(st.get(k, 60)) * float(w[k])
	return roundi(s)

static func _player(rng: RandomNumberGenerator, team: Dictionary, role: String, pos: String, number: int, used: Dictionary, bench: bool) -> Dictionary:
	var nm := ""
	var havuz := str(team.get("havuz", ""))
	var yabanci := ""
	if havuz != "" and rng.randf() < 0.3:
		var hepsi := Ligler.ADLAR.keys()
		yabanci = hepsi[rng.randi() % hepsi.size()]
	while nm == "" or used.has(nm):
		if havuz != "":
			var hv := Ligler.ad_havuzu(havuz if yabanci == "" else yabanci)
			nm = "%s %s" % [hv[0][rng.randi() % hv[0].size()], hv[1][rng.randi() % hv[1].size()]]
			continue
		nm = "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]]
	used[nm] = true
	var base: float = float(team.rating) + rng.randf_range(-6.0, 5.0) - (4.0 if bench else 0.0)
	var wing := pos in ["SLK", "SĞK", "SLO", "SĞO", "SLB", "SĞB"]
	var r := func(v: float, lo: float, hi: float) -> float: return roundf(clampf(v + rng.randf_range(-5, 5), lo, hi))
	var st := {
		"pace": r.call(base + (4.0 if role == "FWD" else (-4.0 if role == "DEF" else 0.0)) + (5.0 if wing else 0.0), 50, 97),
		"passing": r.call(base + (4.0 if role == "MID" else -2.0), 45, 97),
		"shooting": r.call(base + (6.0 if role == "FWD" else (-12.0 if role == "DEF" else -2.0)), 30, 97),
		"defending": r.call(base + (7.0 if role == "DEF" else (-14.0 if role == "FWD" else -3.0)) + (4.0 if pos == "DOS" else 0.0), 25, 97),
		"dribbling": r.call(base + (5.0 if role == "FWD" else (2.0 if role == "MID" else -6.0)) + (4.0 if wing else 0.0), 35, 97),
		"physical": r.call(base + (4.0 if role == "DEF" or pos == "SNT" else -1.0), 45, 97),
		"stamina": r.call(base + (5.0 if role == "MID" else 0.0), 50, 97),
		"keeping": r.call(base + (4.0 if role == "GK" else -50.0), 15, 97),
	}
	if role == "GK":
		st.shooting = minf(st.shooting, 40)
		st.dribbling = minf(st.dribbling, 50)
	var skill := clampi(1 + int((st.dribbling - 55.0) / 9.0), 1, 5) if role != "GK" else 1
	var look := {"skin": rng.randi() % 6, "hair_color": rng.randi() % 6, "hair_style": rng.randi() % 6,
		"beard": [0.0, 0.0, 0.0, 0.45, 0.85][rng.randi() % 5], "height": rng.randf_range(0.95, 1.05) + (0.03 if role == "GK" else 0.0)}
	# Vücut yapısı addan türetilir (rng sırası, yani mevcut kadrolar değişmez)
	look["build"] = clampf(float(absi(hash(nm + str(number))) % 1000) / 500.0 - 1.0 + (0.25 if role == "DEF" or role == "GK" else 0.0) - (0.2 if role == "MID" else 0.0), -1.0, 1.0)
	look["face"] = absi(hash(nm + "yuz")) % 997
	if look.hair_style == 5 and rng.randf() < 0.5:
		look.hair_style = 0
	return {"name": nm, "role": role, "pos": pos, "number": number, "stats": st, "overall": overall(role, st),
		"foot": "L" if rng.randf() < 0.24 else "R", "skill": skill, "look": look}

## 18 kişilik kadro: ilk 11 (dizilişe göre) + 7 yedek. formation boşsa kulübün dizilişi.
static func squad(i: int, formation := "") -> Array:
	var t := get_team(i)
	var f: String = formation if FORMATIONS.has(formation) else t.formation
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (i + 3) if not t.has("havuz") else hash(str(t.anahtar))
	var used := {}
	var out := []
	# Oyuncu kimlikleri kulübe bağlı kalır: önce kulübün asıl dizilişine göre üretilir, sonra istenen dizilişe yerleşir.
	var base_f: String = t.formation
	var roles: Array = ROLES[base_f]
	var pool := []
	for k in 11:
		pool.append(_player(rng, t, roles[k], POS[base_f][k], NUMBERS[base_f][k], used, false))
	var bench := []
	for k in 7:
		bench.append(_player(rng, t, BENCH_ROLES[k], BENCH_POS[k], BENCH_NUMBERS[k], used, true))
	if f == base_f:
		out = pool.duplicate()
		out.append_array(bench)
	else:
		out = _rearrange(pool, bench, f)
	for k in out.size():
		out[k] = (out[k] as Dictionary).duplicate()
		if k < 11:
			out[k]["slot"] = FORMATIONS[f][k]
			out[k]["role"] = ROLES[f][k]
			out[k]["pos"] = POS[f][k]
		else:
			out[k]["slot"] = Vector2.ZERO
	return out

## Yeni dizilişe geçerken her mevkiye en uygun oyuncuyu seçer (ilk 11 + yedeklerden; rol uyumu öncelikli).
static func _rearrange(pool: Array, bench: Array, f: String) -> Array:
	var cand := pool.duplicate()
	cand.append_array(bench)
	var roles: Array = ROLES[f]
	var out := []
	out.resize(11)
	var taken := {}
	for pass_i in 2:
		for k in 11:
			if out[k] != null:
				continue
			var best: Dictionary = {}
			var bs := -INF
			for c: Dictionary in cand:
				if taken.has(c.name):
					continue
				var match_role: bool = c.role == roles[k]
				if pass_i == 0 and not match_role:
					continue
				var sc := float(c.overall) + (0.0 if match_role else -12.0) + (6.0 if pool.has(c) else 0.0)
				if sc > bs:
					bs = sc
					best = c
			if not best.is_empty():
				out[k] = best
				taken[best.name] = true
	var bench_left := []
	for c: Dictionary in cand:
		if not taken.has(c.name):
			bench_left.append(c)
	var res := out.duplicate()
	res.append_array(bench_left.slice(0, 7))
	return res

static var _guc := {}
static func team_overall(i: int) -> int:
	if _guc.has(i):
		return _guc[i]
	var sq := squad(i)
	var s := 0
	for k in 11:
		s += int(sq[k].overall)
	_guc[i] = roundi(s / 11.0)
	return _guc[i]
