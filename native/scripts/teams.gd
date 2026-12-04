class_name Teams
## Kurgusal kulüpler (gerçek kulüp/oyuncu adı yok).

const LIST := [
	{"name": "Boğaziçi SK", "short": "BOĞ", "shirt": Color(0.05, 0.13, 0.42), "trim": Color(0.25, 0.85, 0.95), "shorts": Color(0.04, 0.08, 0.25), "socks": Color(0.05, 0.13, 0.42), "rating": 86, "formation": "4-3-3"},
	{"name": "Başkent Gücü", "short": "BAŞ", "shirt": Color(0.72, 0.05, 0.07), "trim": Color(0.06, 0.06, 0.07), "shorts": Color(0.06, 0.06, 0.07), "socks": Color(0.72, 0.05, 0.07), "rating": 84, "formation": "4-4-2"},
	{"name": "Ege Fırtınası", "short": "EGE", "shirt": Color(0.06, 0.62, 0.68), "trim": Color(0.96, 0.96, 0.96), "shorts": Color(0.96, 0.96, 0.96), "socks": Color(0.06, 0.62, 0.68), "rating": 82, "formation": "4-2-3-1"},
	{"name": "Karadeniz Dalgası", "short": "KAR", "shirt": Color(0.05, 0.45, 0.2), "trim": Color(0.95, 0.95, 0.92), "shorts": Color(0.95, 0.95, 0.92), "socks": Color(0.05, 0.45, 0.2), "rating": 80, "formation": "4-4-2"},
	{"name": "Akdeniz Güneşi", "short": "AKD", "shirt": Color(0.98, 0.5, 0.06), "trim": Color(0.08, 0.1, 0.2), "shorts": Color(0.08, 0.1, 0.2), "socks": Color(0.98, 0.5, 0.06), "rating": 79, "formation": "4-3-3"},
	{"name": "Kapadokya Atlıları", "short": "KAP", "shirt": Color(0.38, 0.12, 0.55), "trim": Color(0.95, 0.78, 0.25), "shorts": Color(0.38, 0.12, 0.55), "socks": Color(0.95, 0.78, 0.25), "rating": 78, "formation": "4-2-3-1"},
	{"name": "Trakya Yıldızı", "short": "TRA", "shirt": Color(0.96, 0.96, 0.95), "trim": Color(0.85, 0.08, 0.12), "shorts": Color(0.85, 0.08, 0.12), "socks": Color(0.96, 0.96, 0.95), "rating": 77, "formation": "4-3-3"},
	{"name": "Toros Kartalları", "short": "TOR", "shirt": Color(0.1, 0.1, 0.11), "trim": Color(0.75, 0.76, 0.8), "shorts": Color(0.1, 0.1, 0.11), "socks": Color(0.75, 0.76, 0.8), "rating": 81, "formation": "4-4-2"},
]

const FIRST := ["Emre", "Burak", "Kerem", "Arda", "Mert", "Ozan", "Deniz", "Barış", "Cem", "Tolga", "Umut", "Kaan", "Serkan", "Onur", "Yiğit", "Efe", "Selim", "Alp", "Berk", "Can", "Eren", "Hakan", "Koray", "Levent", "Murat", "Okan", "Sinan", "Tuna", "Volkan", "Yusuf"]
const LAST := ["Aydın", "Kaya", "Demir", "Şahin", "Çelik", "Yıldız", "Öztürk", "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt", "Özdemir", "Polat", "Erdem", "Güneş", "Akın", "Tekin", "Bulut", "Yalçın", "Ateş", "Bozkurt", "Uçar", "Keskin", "Tunç", "Sezer", "Ekinci"]

# Saldırı yönü +x için kendi yarı sahasında dizilim (metre).
const FORMATIONS := {
	"4-3-3": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-24, -12), Vector2(-27, 0), Vector2(-24, 12), Vector2(-9, -22), Vector2(-5, 0), Vector2(-9, 22)],
	"4-4-2": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-22, -22), Vector2(-25, -7), Vector2(-25, 7), Vector2(-22, 22), Vector2(-6, -6), Vector2(-6, 6)],
	"4-2-3-1": [Vector2(-50, 0), Vector2(-36, -22), Vector2(-39, -8), Vector2(-39, 8), Vector2(-36, 22), Vector2(-29, -7), Vector2(-29, 7), Vector2(-15, -20), Vector2(-17, 0), Vector2(-15, 20), Vector2(-5, 0)],
}
const ROLES := {
	"4-3-3": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "FWD", "FWD", "FWD"],
	"4-4-2": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "FWD", "FWD"],
	"4-2-3-1": ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "MID", "MID", "FWD"],
}
const NUMBERS := [1, 3, 4, 5, 2, 8, 6, 10, 7, 9, 11]

static func count() -> int:
	return LIST.size()

static func get_team(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]

static func squad(i: int) -> Array:
	var t := get_team(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (i + 3)
	var roles: Array = ROLES[t.formation]
	var out := []
	var used := {}
	for k in 11:
		var nm := ""
		while nm == "" or used.has(nm):
			nm = "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]]
		used[nm] = true
		var base: float = float(t.rating) + rng.randf_range(-6.0, 5.0)
		var role: String = roles[k]
		var st := {
			"pace": clampf(base + (4.0 if role == "FWD" else (-4.0 if role == "DEF" else 0.0)) + rng.randf_range(-5, 5), 55, 97),
			"passing": clampf(base + (4.0 if role == "MID" else -2.0) + rng.randf_range(-5, 5), 50, 97),
			"shooting": clampf(base + (6.0 if role == "FWD" else (-12.0 if role == "DEF" else -2.0)) + rng.randf_range(-5, 5), 35, 97),
			"defending": clampf(base + (7.0 if role == "DEF" else (-14.0 if role == "FWD" else -3.0)) + rng.randf_range(-5, 5), 30, 97),
			"keeping": clampf(base + (4.0 if role == "GK" else -50.0), 20, 97),
		}
		out.append({"name": nm, "role": role, "number": NUMBERS[k], "stats": st, "slot": FORMATIONS[t.formation][k],
			"skin": rng.randi() % 5, "hair": rng.randi() % 5})
	return out
