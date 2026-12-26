class_name UiArt
## Arayüz çizimleri (kod ile, dış görsel yok): kulüp armaları, menü simgeleri, cam panel, degrade.
## Armalar kurgusaldır: kulübün forma renklerinden üretilir (gerçek kulüp arması yok).

static func shield(c: Vector2, s: float) -> PackedVector2Array:
	# Üstü hafif dalgalı, altı sivri kalkan (s = yükseklik)
	var w := s * 0.4
	var pts := PackedVector2Array()
	pts.append(c + Vector2(-w, -s * 0.42))
	pts.append(c + Vector2(-w * 0.45, -s * 0.47))
	pts.append(c + Vector2(0, -s * 0.5))
	pts.append(c + Vector2(w * 0.45, -s * 0.47))
	pts.append(c + Vector2(w, -s * 0.42))
	for i in range(1, 9):
		var k := i / 8.0
		pts.append(c + Vector2(w * cos(k * PI * 0.5) * (1.0 - 0.1 * k), -s * 0.42 + k * s * 0.92 - 0.04 * s * sin(k * PI)))
	for i in range(7, 0, -1):
		var k := i / 8.0
		pts.append(c + Vector2(-w * cos(k * PI * 0.5) * (1.0 - 0.1 * k), -s * 0.42 + k * s * 0.92 - 0.04 * s * sin(k * PI)))
	return pts

static func _scaled(poly: PackedVector2Array, c: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(c + (p - c) * k)
	return out

static func star_poly(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		out.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	return out

static func _arma_bicim(c: Vector2, s: float, bicim: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if bicim == 1:                 # yuvarlak
		for i in 36:
			pts.append(c + Vector2.from_angle(i * TAU / 36.0) * s * 0.44)
	else:                          # düz üstlü, altı yuvarlak geniş kalkan
		pts.append(c + Vector2(-s * 0.39, -s * 0.46))
		pts.append(c + Vector2(s * 0.39, -s * 0.46))
		for i in 13:
			var a := i * PI / 12.0
			pts.append(c + Vector2(cos(a) * s * 0.39, s * 0.02 + sin(a) * s * 0.45))
	return pts

## Kulüp arması: dış metal çerçeve, forma rengi zemin + desen (çizgi/şerit/kuşak), üst bant, yıldız, kısa ad.
static func crest(ci: CanvasItem, c: Vector2, s: float, team_idx: int, label := true) -> void:
	var t: Dictionary = Teams.get_team(team_idx)
	var k: Dictionary = t.home
	var a: Color = k.shirt
	var b: Color = k.get("shirt2", k.trim)
	if Teams.color_dist(a, b) < 0.15:
		b = k.trim
	# Gerçek kulüplerde armanın kendisi değil, oyunun çizdiği üç yalın biçimden biri (kulüp adından seçilir)
	var bicim := absi(hash(str(t.get("anahtar", "")))) % 3 if t.has("havuz") else 0
	var outer := shield(c, s) if bicim == 0 else _arma_bicim(c, s, bicim)
	ci.draw_colored_polygon(_scaled(outer, c + Vector2(0, s * 0.03), 1.04), Color(0, 0, 0, 0.45))
	ci.draw_colored_polygon(outer, Color(0.86, 0.88, 0.92))
	var inner := _scaled(outer, c + Vector2(0, s * 0.01), 0.86)
	ci.draw_colored_polygon(inner, a)
	var pat := int(k.pattern)
	var parts: Array = []
	var w := s * 0.46 if bicim == 1 else s * 0.4
	match pat:
		1, 6:
			var n := 7 if pat == 1 else 5
			for i in n:
				if i % 2 == 1:
					var x0 := -w + i * 2.0 * w / n
					parts.append(PackedVector2Array([c + Vector2(x0, -s), c + Vector2(x0 + 2.0 * w / n, -s), c + Vector2(x0 + 2.0 * w / n, s), c + Vector2(x0, s)]))
		2:
			for i in 4:
				var y0 := -s * 0.2 + i * s * 0.18
				parts.append(PackedVector2Array([c + Vector2(-w, y0), c + Vector2(w, y0), c + Vector2(w, y0 + s * 0.09), c + Vector2(-w, y0 + s * 0.09)]))
		3:
			parts.append(PackedVector2Array([c + Vector2(0, -s), c + Vector2(w, -s), c + Vector2(w, s), c + Vector2(0, s)]))
		4:
			parts.append(PackedVector2Array([c + Vector2(-w, -s * 0.3), c + Vector2(-w, -s * 0.08), c + Vector2(w, s * 0.4), c + Vector2(w, s * 0.18)]))
		7:
			parts.append(PackedVector2Array([c + Vector2(-w, -s * 0.2), c + Vector2(-w * 0.7, -s * 0.2), c + Vector2(0, s * 0.18), c + Vector2(w * 0.7, -s * 0.2), c + Vector2(w, -s * 0.2), c + Vector2(0, s * 0.34)]))
		_:
			parts.append(PackedVector2Array([c + Vector2(-w * 0.18, -s), c + Vector2(w * 0.18, -s), c + Vector2(w * 0.18, s), c + Vector2(-w * 0.18, s)]))
	for pp: PackedVector2Array in parts:
		for q: PackedVector2Array in Geometry2D.intersect_polygons(pp, inner):
			ci.draw_colored_polygon(q, b)
	# üst bant
	var band := PackedVector2Array([c + Vector2(-w, -s * 0.5), c + Vector2(w, -s * 0.5), c + Vector2(w, -s * 0.2), c + Vector2(-w, -s * 0.2)])
	for q: PackedVector2Array in Geometry2D.intersect_polygons(band, inner):
		ci.draw_colored_polygon(q, a.darkened(0.45))
	ci.draw_colored_polygon(star_poly(c + Vector2(0, -s * 0.31), s * 0.075), Color(1, 0.85, 0.3))
	# parlama
	var gl := PackedVector2Array([c + Vector2(-w, -s * 0.5), c + Vector2(0, -s * 0.5), c + Vector2(-w * 0.5, s * 0.3), c + Vector2(-w, s * 0.1)])
	for q: PackedVector2Array in Geometry2D.intersect_polygons(gl, inner):
		ci.draw_colored_polygon(q, Color(1, 1, 1, 0.12))
	ci.draw_polyline(inner + PackedVector2Array([inner[0]]), k.trim, maxf(1.5, s * 0.025), true)
	if label and s >= 60:
		var f := ThemeDB.fallback_font
		var fs := int(s * 0.17)
		var pos := c + Vector2(-w, s * 0.12)
		ci.draw_string_outline(f, pos, str(t.short), HORIZONTAL_ALIGNMENT_CENTER, w * 2.0, fs, maxi(2, fs / 5), Color(0, 0, 0, 0.75))
		ci.draw_string(f, pos, str(t.short), HORIZONTAL_ALIGNMENT_CENTER, w * 2.0, fs, Color.WHITE)

## Küçük ülke bayrağı (sade çizim). spec: Ligler.ULKELER'deki bayrak kodu.
const _BR := {"B": Color(0.96, 0.96, 0.96), "K": Color(0.82, 0.07, 0.12), "M": Color(0.05, 0.25, 0.62), "L": Color(0.03, 0.1, 0.32), "Y": Color(0.0, 0.48, 0.24),
	"A": Color(1.0, 0.82, 0.1), "S": Color(0.06, 0.06, 0.07), "C": Color(0.45, 0.72, 0.92), "O": Color(0.98, 0.5, 0.1)}
static func bayrak(ci: CanvasItem, r: Rect2, spec: String) -> void:
	var tur := spec.get_slice(":", 0)
	var k := spec.get_slice(":", 1)
	var p := r.position
	var s := r.size
	var c := r.get_center()
	var serit := func(renk: String, yatay: bool) -> void:
		var n := renk.length()
		for i in n:
			ci.draw_rect(Rect2(p + (Vector2(0, s.y * i / n) if yatay else Vector2(s.x * i / n, 0)), Vector2(s.x, s.y / n) if yatay else Vector2(s.x / n, s.y)), _BR[renk[i]])
	var hac := func(x: float, w: float, renk: Color) -> void:
		ci.draw_rect(Rect2(p + Vector2(x - w * 0.5, 0), Vector2(w, s.y)), renk)
		ci.draw_rect(Rect2(p + Vector2(0, (s.y - w) * 0.5), Vector2(s.x, w)), renk)
	var hilal := func(o: Vector2, b: float, on: Color, zemin: Color) -> void:
		ci.draw_circle(o, b, on)
		ci.draw_circle(o + Vector2(b * 0.28, 0), b * 0.8, zemin)
	match tur:
		"y": serit.call(k, true)
		"d": serit.call(k, false)
		"h":
			ci.draw_rect(r, _BR[k[0]])
			var x := s.x * (0.5 if k == "BK" else 0.38)
			hac.call(x, s.y * 0.24, _BR[k[1]] if k.length() < 3 else _BR.B)
			if k.length() > 2:
				hac.call(x, s.y * 0.12, _BR[k[2]])
		_:
			match k:
				"TR":
					ci.draw_rect(r, _BR.K)
					hilal.call(p + s * Vector2(0.38, 0.5), s.y * 0.29, _BR.B, _BR.K)
					ci.draw_colored_polygon(star_poly(p + s * Vector2(0.63, 0.5), s.y * 0.15), _BR.B)
				"PT":
					ci.draw_rect(r, _BR.K)
					ci.draw_rect(Rect2(p, Vector2(s.x * 0.4, s.y)), _BR.Y)
					ci.draw_circle(p + s * Vector2(0.4, 0.5), s.y * 0.22, _BR.A)
					ci.draw_circle(p + s * Vector2(0.4, 0.5), s.y * 0.13, _BR.K)
				"SC":
					ci.draw_rect(r, Color(0.0, 0.37, 0.72))
					ci.draw_line(p, r.end, _BR.B, s.y * 0.16)
					ci.draw_line(p + Vector2(s.x, 0), p + Vector2(0, s.y), _BR.B, s.y * 0.16)
				"CH":
					ci.draw_rect(r, _BR.K)
					ci.draw_rect(Rect2(c - Vector2(s.y * 0.32, s.y * 0.1), Vector2(s.y * 0.64, s.y * 0.2)), _BR.B)
					ci.draw_rect(Rect2(c - Vector2(s.y * 0.1, s.y * 0.32), Vector2(s.y * 0.2, s.y * 0.64)), _BR.B)
				"GR", "UY":
					serit.call("MBMBMBMBM" if k == "GR" else "BMBMBMBMB", true)
					var a := s.y * 5.0 / 9.0
					ci.draw_rect(Rect2(p, Vector2(a, a)), _BR.M if k == "GR" else _BR.B)
					if k == "GR":
						ci.draw_rect(Rect2(p + Vector2(a * 0.4, 0), Vector2(a * 0.2, a)), _BR.B)
						ci.draw_rect(Rect2(p + Vector2(0, a * 0.4), Vector2(a, a * 0.2)), _BR.B)
					else:
						ci.draw_colored_polygon(star_poly(p + Vector2(a, a) * 0.5, a * 0.42), _BR.A)
				"CZ":
					serit.call("BK", true)
					ci.draw_colored_polygon(PackedVector2Array([p, p + s * Vector2(0.5, 0.5), p + Vector2(0, s.y)]), _BR.M)
				"HR", "RS", "SK", "SI":
					serit.call({"HR": "KBM", "RS": "KMB", "SK": "BMK", "SI": "BMK"}[k], true)
					var o: Vector2 = p + s * (Vector2(0.5, 0.5) if k == "HR" else (Vector2(0.27, 0.32) if k == "SI" else Vector2(0.34, 0.5)))
					var b := s.y * (0.2 if k == "SI" else 0.3)
					ci.draw_colored_polygon(shield(o, b * 2.0), _BR.B if k != "RS" else _BR.K)
					if k == "HR":
						for i in 2:
							ci.draw_rect(Rect2(o + Vector2(-b * 0.6 + i * b * 0.6, -b * 0.6 + i * b * 0.6), Vector2(b * 0.6, b * 0.6)), _BR.K)
					else:
						ci.draw_colored_polygon(shield(o, b * 1.6), {"RS": _BR.B, "SK": _BR.K, "SI": _BR.M}[k])
				"BA":
					ci.draw_rect(r, _BR.M)
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(s.x * 0.26, 0), p + Vector2(s.x * 0.78, 0), p + Vector2(s.x * 0.78, s.y)]), _BR.A)
				"AL":
					ci.draw_rect(r, _BR.K)
					for i in [-1, 1]:
						ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s.y * 0.3), c + Vector2(i * s.y * 0.36, -s.y * 0.14), c + Vector2(i * s.y * 0.22, s.y * 0.12), c + Vector2(0, s.y * 0.34)]), _BR.S)
				"AZ":
					serit.call("CKY", true)
					hilal.call(c - Vector2(s.y * 0.05, 0), s.y * 0.14, _BR.B, _BR.K)
					ci.draw_colored_polygon(star_poly(c + Vector2(s.y * 0.13, 0), s.y * 0.07), _BR.B)
				"CY":
					ci.draw_rect(r, _BR.B)
					ci.draw_colored_polygon(PackedVector2Array([c + s * Vector2(-0.24, 0.02), c + s * Vector2(-0.05, -0.12), c + s * Vector2(0.26, -0.28), c + s * Vector2(0.08, 0.04), c + s * Vector2(-0.12, 0.14)]), Color(0.85, 0.52, 0.05))
				"IL":
					ci.draw_rect(r, _BR.B)
					for y in [0.12, 0.76]:
						ci.draw_rect(Rect2(p + Vector2(0, s.y * y), Vector2(s.x, s.y * 0.12)), _BR.M)
					for a in [-PI * 0.5, PI * 0.5]:
						var t := PackedVector2Array()
						for i in 4:
							t.append(c + Vector2.from_angle(a + i * TAU / 3.0) * s.y * 0.18)
						ci.draw_polyline(t, _BR.M, maxf(1.0, s.y * 0.04), true)
				"BR":
					ci.draw_rect(r, _BR.Y)
					ci.draw_colored_polygon(PackedVector2Array([c + s * Vector2(-0.42, 0), c + s * Vector2(0, -0.38), c + s * Vector2(0.42, 0), c + s * Vector2(0, 0.38)]), _BR.A)
					ci.draw_circle(c, s.y * 0.2, _BR.M)
				"US":
					serit.call("KBKBKBK", true)
					ci.draw_rect(Rect2(p, s * Vector2(0.44, 0.57)), _BR.L)
					for i in 6:
						ci.draw_circle(p + s * Vector2(0.08 + (i % 3) * 0.14, 0.17 + (i / 3) * 0.23), maxf(1.0, s.y * 0.045), _BR.B)
				"SA":
					ci.draw_rect(r, Color(0.0, 0.42, 0.2))
					ci.draw_rect(Rect2(p + s * Vector2(0.24, 0.3), s * Vector2(0.52, 0.16)), _BR.B)
					ci.draw_rect(Rect2(p + s * Vector2(0.26, 0.64), s * Vector2(0.48, 0.05)), _BR.B)
				"JP":
					ci.draw_rect(r, _BR.B)
					ci.draw_circle(c, s.y * 0.3, Color(0.74, 0.0, 0.18))
				_:
					vgrad(ci, r, Color(0.1, 0.45, 1.0), Color(0.03, 0.12, 0.4))
					ci.draw_colored_polygon(star_poly(c, s.y * 0.32), _BR.A)
	ci.draw_rect(r, Color(0, 0, 0, 0.45), false, 1.5)

## Dikey degrade dikdörtgen
static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bot: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))

## Menü simgeleri (s = yaklaşık boyut)
static func icon(ci: CanvasItem, name: String, c: Vector2, s: float, col := Color.WHITE) -> void:
	var lw := maxf(2.0, s * 0.07)
	match name:
		"ball":
			ci.draw_circle(c, s * 0.5, col)
			ci.draw_colored_polygon(_pent(c, s * 0.17, -PI * 0.5), Color(0.08, 0.1, 0.16))
			for i in 5:
				var a := -PI * 0.5 + i * TAU / 5.0
				var p := c + Vector2.from_angle(a) * s * 0.42
				ci.draw_colored_polygon(_pent(p, s * 0.1, a + PI), Color(0.08, 0.1, 0.16))
				ci.draw_line(c + Vector2.from_angle(a) * s * 0.17, p, Color(0.08, 0.1, 0.16), lw * 0.5)
			ci.draw_arc(c, s * 0.5, 0, TAU, 32, Color(0, 0, 0, 0.4), lw * 0.4, true)
		"league":
			var sh := shield(c, s)
			ci.draw_colored_polygon(sh, Color(col, 0.18))
			ci.draw_polyline(sh + PackedVector2Array([sh[0]]), col, lw, true)
			ci.draw_colored_polygon(star_poly(c + Vector2(0, -s * 0.04), s * 0.22), col)
		"cup":
			var g := Color(1, 0.82, 0.3)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.32, -s * 0.45), c + Vector2(s * 0.32, -s * 0.45), c + Vector2(s * 0.26, -s * 0.1), c + Vector2(s * 0.08, s * 0.08), c + Vector2(-s * 0.08, s * 0.08), c + Vector2(-s * 0.26, -s * 0.1)]), g)
			ci.draw_arc(c + Vector2(-s * 0.32, -s * 0.3), s * 0.13, PI * 0.5, PI * 1.5, 12, g, lw, true)
			ci.draw_arc(c + Vector2(s * 0.32, -s * 0.3), s * 0.13, -PI * 0.5, PI * 0.5, 12, g, lw, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.05, s * 0.08), Vector2(s * 0.1, s * 0.2)), g)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.24, s * 0.28), Vector2(s * 0.48, s * 0.14)), g.darkened(0.25))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.18, -s * 0.42), c + Vector2(-s * 0.06, -s * 0.42), c + Vector2(-s * 0.14, -s * 0.1)]), Color(1, 1, 1, 0.35))
		"pens":
			ci.draw_arc(c, s * 0.45, 0, TAU, 40, col, lw, true)
			ci.draw_arc(c, s * 0.28, 0, TAU, 32, col, lw, true)
			ci.draw_circle(c, s * 0.1, col)
			ci.draw_line(c + Vector2(s * 0.1, -s * 0.1), c + Vector2(s * 0.55, -s * 0.55), col, lw)
		"demo":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.48, -s * 0.36), Vector2(s * 0.96, s * 0.62)), col, false, lw)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.1, -s * 0.2), c + Vector2(s * 0.16, -s * 0.05), c + Vector2(-s * 0.1, s * 0.1)]), col)
			ci.draw_line(c + Vector2(-s * 0.2, s * 0.42), c + Vector2(s * 0.2, s * 0.42), col, lw)
			ci.draw_line(c + Vector2(0, s * 0.26), c + Vector2(0, s * 0.42), col, lw)
		"tactics":
			for p: Vector2 in [Vector2(-0.35, -0.3), Vector2(0.35, 0.3)]:
				var q := c + p * s
				ci.draw_line(q + Vector2(-s * 0.1, -s * 0.1), q + Vector2(s * 0.1, s * 0.1), col, lw)
				ci.draw_line(q + Vector2(s * 0.1, -s * 0.1), q + Vector2(-s * 0.1, s * 0.1), col, lw)
			ci.draw_arc(c + Vector2(s * 0.35, -s * 0.3), s * 0.12, 0, TAU, 16, col, lw, true)
			ci.draw_arc(c + Vector2(-s * 0.35, s * 0.3), s * 0.12, 0, TAU, 16, col, lw, true)
			ci.draw_line(c + Vector2(-s * 0.2, -s * 0.15), c + Vector2(s * 0.2, s * 0.15), col, lw * 0.7)
		"squad":
			ci.draw_circle(c + Vector2(-s * 0.18, -s * 0.18), s * 0.15, Color(col, 0.7))
			ci.draw_colored_polygon(_half_disc(c + Vector2(-s * 0.18, s * 0.3), s * 0.28), Color(col, 0.7))
			ci.draw_circle(c + Vector2(s * 0.12, -s * 0.12), s * 0.17, col)
			ci.draw_colored_polygon(_half_disc(c + Vector2(s * 0.12, s * 0.38), s * 0.32), col)
		"settings":
			ci.draw_arc(c, s * 0.26, 0, TAU, 24, col, lw * 1.6, true)
			for i in 8:
				var an := TAU * i / 8.0
				ci.draw_line(c + Vector2.from_angle(an) * s * 0.3, c + Vector2.from_angle(an) * s * 0.46, col, lw * 2.0)
		"exit":
			ci.draw_arc(c, s * 0.36, -PI * 0.5 + 0.7, PI * 1.5 - 0.7, 28, col, lw, true)
			ci.draw_line(c + Vector2(0, -s * 0.5), c + Vector2(0, -s * 0.05), col, lw)
		"sun":
			ci.draw_circle(c, s * 0.22, col)
			for i in 8:
				var an := TAU * i / 8.0
				ci.draw_line(c + Vector2.from_angle(an) * s * 0.32, c + Vector2.from_angle(an) * s * 0.46, col, lw)
		"moon":
			ci.draw_circle(c, s * 0.34, col)
			ci.draw_circle(c + Vector2(s * 0.16, -s * 0.1), s * 0.28, Color(0.05, 0.08, 0.16))
		"cloud":
			for p: Vector3 in [Vector3(-0.18, 0.06, 0.2), Vector3(0.08, -0.06, 0.26), Vector3(0.28, 0.08, 0.18)]:
				ci.draw_arc(c + Vector2(p.x, p.y) * s, p.z * s, PI * 0.9, PI * 2.1, 16, col, lw, true)
			ci.draw_line(c + Vector2(-s * 0.38, s * 0.26), c + Vector2(s * 0.46, s * 0.26), col, lw)
		"rain":
			icon(ci, "cloud", c + Vector2(0, -s * 0.12), s * 0.9, col)
			for i in 3:
				var x := -s * 0.2 + i * s * 0.2
				ci.draw_line(c + Vector2(x, s * 0.25), c + Vector2(x - s * 0.08, s * 0.45), col, lw)
		"whistle":
			ci.draw_arc(c + Vector2(-s * 0.08, s * 0.08), s * 0.26, 0, TAU, 24, col, lw, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.08, -s * 0.18), Vector2(s * 0.5, s * 0.16)), col)
			ci.draw_circle(c + Vector2(-s * 0.08, s * 0.08), s * 0.08, col)
		"pad_a", "pad_b", "pad_x", "pad_y":
			var cc: Color = {"pad_a": Color(0.3, 0.85, 0.4), "pad_b": Color(0.95, 0.3, 0.3), "pad_x": Color(0.3, 0.6, 1.0), "pad_y": Color(1, 0.8, 0.2)}[name]
			ci.draw_circle(c, s * 0.5, Color(0.04, 0.05, 0.08, 0.85))
			ci.draw_arc(c, s * 0.46, 0, TAU, 24, cc, lw, true)
			var f := ThemeDB.fallback_font
			var fs := int(s * 0.6)
			ci.draw_string(f, c + Vector2(-s * 0.5, fs * 0.36), name.substr(4).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, s, fs, cc)

static func _pent(c: Vector2, r: float, a0: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 5:
		out.append(c + Vector2.from_angle(a0 + i * TAU / 5.0) * r)
	return out

static func _half_disc(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 13:
		out.append(c + Vector2.from_angle(PI + i * PI / 12.0) * r)
	return out

## Yuvarlatılmış dikdörtgen çokgeni
static func rrect(r: Rect2, rad: float, seg := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	for q in 4:
		for i in seg + 1:
			var a := -PI * 0.5 + q * PI * 0.5 + i * PI * 0.5 / seg
			out.append(cs[q] + Vector2.from_angle(a) * rad)
	return out

## Cam panel: dikey degrade dolgu, üstte ince parlama, çerçeve
static func glass(ci: CanvasItem, r: Rect2, rad: float, top: Color, bot: Color, border := Color(1, 1, 1, 0.16), bw := 2.0) -> void:
	var poly := rrect(r, rad)
	var cols := PackedColorArray()
	for p in poly:
		cols.append(top.lerp(bot, clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)))
	ci.draw_polygon(poly, cols)
	var hl := PackedVector2Array([r.position + Vector2(rad, 2), Vector2(r.end.x - rad, r.position.y + 2), Vector2(r.end.x - rad * 2.0, r.position.y + r.size.y * 0.42), Vector2(r.position.x + rad, r.position.y + r.size.y * 0.42)])
	ci.draw_colored_polygon(hl, Color(1, 1, 1, 0.045))
	if bw > 0.0:
		ci.draw_polyline(poly + PackedVector2Array([poly[0]]), border, bw, true)

static func stars(ci: CanvasItem, c: Vector2, r: float, rating: int) -> void:
	for i in 5:
		var full := rating >= 64 + i * 5            # 3.37: 60'lık kulüpten 90'lık kulübe beş yıldız
		var half := not full and rating >= 61.5 + i * 5
		var p := c + Vector2((i - 2) * r * 2.3, 0)
		ci.draw_colored_polygon(star_poly(p, r), Color(1, 0.8, 0.2) if full else (Color(1, 0.8, 0.2, 0.6) if half else Color(1, 1, 1, 0.18)))
