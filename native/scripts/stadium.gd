class_name Stadium
## Kapalı kase stadyum: iki katlı tribün (köşeler dolu), çatı + ışık şeridi, VIP camları, dev ekranlar,
## LED panolar ve tribün şerit ekranı, seyirci kartları (tezahürat, dalga), saha, kaleler ve esneyen ağ,
## köşe bayrakları, yedek kulübeleri; gündüz / akşam / gece ve yağmur.

const HX := 54.0
const HZ := 35.0
const GOAL_W := 3.66
const GOAL_H := 2.44
const GOAL_D := 2.2
const A0 := HX + 7.5          # alt tribün ön duvarı (kale arkası)
const B0 := HZ + 7.0          # alt tribün ön duvarı (yan)
const R0 := 9.0               # köşe yarıçapı
const ARC := 8
const LT_ROWS := 15
const UT_ROWS := 18
const SEAT := 0.55
const SPONSORS := ["DERBİ", "ANADOLU ENERJİ", "BOĞAZ TELEKOM", "YILDIZ SPOR", "MAVİ HAVAYOLLARI", "GÜNEŞ İÇECEK",
	"TURKUAZ SİGORTA", "KARTAL OTOMOTİV", "ÇINAR BANKASI", "DERBİ LİGİ", "POYRAZ ENERJİ", "ATLAS KARGO"]
const AD_COLS := [[Color(0.03, 0.25, 0.85), Color(0.0, 0.75, 0.95)], [Color(0.85, 0.06, 0.12), Color(0.98, 0.55, 0.08)],
	[Color(0.06, 0.6, 0.25), Color(0.85, 0.9, 0.15)], [Color(0.35, 0.05, 0.55), Color(0.95, 0.2, 0.6)], [Color(0.05, 0.05, 0.08), Color(0.95, 0.8, 0.2)]]

static var fan_colors: Array = []      # [ev forma, ev şerit, deplasman forma, deplasman şerit]
static var night := false
static var time_of_day := -1           # -1: night değişkenine göre; 0 gündüz, 1 akşam, 2 gece
static var rain := false
static var team_names := ["EV", "DEP"]

class Geo:
	var st := SurfaceTool.new()
	var count := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## Dörtgen ekler; n yüzün bakması gereken yön (Godot: önden saat yönü).
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u0 := 0.0, u1 := 1.0, v0 := 0.0, v1 := 1.0) -> void:
		var flip := (b - a).cross(c - a).dot(n) > 0.0
		var pts := [a, b, c, d]
		var uvs := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
		var order := [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
		for i in order:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
		count += 6

	func box(c: Vector3, h: Vector3) -> void:
		var x := Vector3(h.x, 0, 0)
		var y := Vector3(0, h.y, 0)
		var z := Vector3(0, 0, h.z)
		quad(c + y - x - z, c + y + x - z, c + y + x + z, c + y - x + z, Vector3.UP)
		quad(c - y - x - z, c - y + x - z, c - y + x + z, c - y - x + z, Vector3.DOWN)
		quad(c + x - y - z, c + x + y - z, c + x + y + z, c + x - y + z, Vector3.RIGHT)
		quad(c - x - y - z, c - x + y - z, c - x + y + z, c - x - y + z, Vector3.LEFT)
		quad(c + z - x - y, c + z + x - y, c + z + x + y, c + z - x + y, Vector3.BACK)
		quad(c - z - x - y, c - z + x - y, c - z + x + y, c - z - x + y, Vector3.FORWARD)

	func instance(root: Node3D, mat: Material, shadows := false) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		if count > 0:
			mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		return mi

## Telefon görünümü (OS mobile; masaüstünde DERBI_MOBILE=1 ile denenir)
## Gerçek (gölge haritalı) güneş gölgesi bu kalitede açık mı? Kapalıysa oyuncular analitik gölge çizer (3.4).
static func real_sun_shadow(q: int) -> bool:
	return q >= 1 and not phone()      # 3.34: oyuncu gölgesi ağdan yere yatırılır (oyuncu_golge.gdshader)

static func phone() -> bool:
	return OS.has_feature("mobile") or OS.get_environment("DERBI_MOBILE") == "1"

static func tod() -> int:
	if time_of_day >= 0:
		return time_of_day
	return 2 if night else 0

static func _m(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _emit(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

## Yuvarlatılmış dikdörtgen halka (saha çevresi, d metre dışarı). Noktalar ve dış normaller; son nokta ilkini tekrarlar.
static func _loop(d: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [Vector2(A0 - R0, B0 - R0), Vector2(-(A0 - R0), B0 - R0), Vector2(-(A0 - R0), -(B0 - R0)), Vector2(A0 - R0, -(B0 - R0))]
	for k in 4:
		for j in ARC + 1:
			var th := (float(k) + float(j) / float(ARC)) * PI * 0.5
			pts.append((cs[k] as Vector2) + Vector2(cos(th), sin(th)) * (R0 + d))
	pts.append(pts[0])
	return pts

static func _loop_n() -> PackedVector2Array:
	var n := PackedVector2Array()
	for k in 4:
		for j in ARC + 1:
			var th := (float(k) + float(j) / float(ARC)) * PI * 0.5
			n.append(Vector2(cos(th), sin(th)))
	n.append(n[0])
	return n

## Halka boyunca dik bir şerit (yüz sahaya bakar).
static func _band(g: Geo, d: float, y0: float, y1: float, inward := true, uscale := 1.0) -> void:
	var p := _loop(d)
	var nl := _loop_n()
	var s := 0.0
	for j in p.size() - 1:
		var L := p[j].distance_to(p[j + 1])
		if L < 0.001:
			continue
		var nn := (nl[j] + nl[j + 1]).normalized() * (-1.0 if inward else 1.0)
		g.quad(_v3(p[j], y0), _v3(p[j + 1], y0), _v3(p[j + 1], y1), _v3(p[j], y1), Vector3(nn.x, 0, nn.y), s * uscale, (s + L) * uscale, 0.0, 1.0)
		s += L

## Yatay halka yüzeyi (d0 içten d1 dışa); y iki kenarda farklı olabilir (eğik çatı).
static func _ring(g: Geo, d0: float, d1: float, y0: float, y1: float, up := true) -> void:
	var a := _loop(d0)
	var b := _loop(d1)
	for j in a.size() - 1:
		if a[j].distance_to(a[j + 1]) < 0.001:
			continue
		var p0 := _v3(a[j], y0)
		var p1 := _v3(a[j + 1], y0)
		var p2 := _v3(b[j + 1], y1)
		var p3 := _v3(b[j], y1)
		var n := (p1 - p0).cross(p3 - p0).normalized()
		if (n.y < 0.0) == up:
			n = -n
		g.quad(p0, p1, p2, p3, n)

static func _aisle(x: float, z: float) -> bool:
	if absf(z) > 40.0 and absf(x) < 60.0:
		return absf(fposmod(x + 12.0, 24.0) / 24.0 - 0.5) * 24.0 < 0.8
	if absf(x) > 60.0 and absf(z) < 33.0:
		return absf(fposmod(z + 13.0, 26.0) / 26.0 - 0.5) * 26.0 < 0.8
	return false

# ------------------------------------------------------------------ kurulum
static func build(root: Node3D, quality: int) -> Dictionary:
	var out := {"yakin": [], "t": 0.0, "ad_t": 0.0, "net_amp": [0.0, 0.0], "flash": 0.0}
	var q := clampi(quality, 0, 2)
	_environment(root, q, out)
	out["pitch"] = _pitch(root, q)
	out["nets"] = [_goal(root, -1.0), _goal(root, 1.0)]
	_bowl(root, q, out)
	_roof(root, q, out)
	_boards(root, out)
	_screens(root, out)
	_flags(root, out)
	_dugouts(root, out)
	_konfeti(root, out)
	_duman(root, out)
	return out

static func _environment(root: Node3D, q: int, out: Dictionary) -> void:
	var t := tod()
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("cim", load("res://assets/saha/cim.png"))
	var amb: Color
	if t == 0:
		sm.set_shader_parameter("top_col", Color(0.16, 0.36, 0.74) if not rain else Color(0.36, 0.4, 0.46))
		sm.set_shader_parameter("hor_col", Color(0.66, 0.77, 0.9) if not rain else Color(0.6, 0.63, 0.67))
		sm.set_shader_parameter("clouds", 0.45 if not rain else 1.0)
		sm.set_shader_parameter("cloud_col", Color(1, 1, 1) if not rain else Color(0.55, 0.57, 0.6))
		amb = Color(0.74, 0.8, 0.9)
	elif t == 1:
		sm.set_shader_parameter("top_col", Color(0.12, 0.16, 0.38))
		sm.set_shader_parameter("hor_col", Color(0.98, 0.56, 0.3) if not rain else Color(0.55, 0.45, 0.42))
		sm.set_shader_parameter("ground_col", Color(0.15, 0.12, 0.14))
		sm.set_shader_parameter("sun_col", Color(1.0, 0.6, 0.3))
		sm.set_shader_parameter("cloud_col", Color(1.0, 0.62, 0.45))
		sm.set_shader_parameter("clouds", 0.55 if not rain else 1.0)
		amb = Color(0.62, 0.55, 0.62)
	else:
		sm.set_shader_parameter("top_col", Color(0.006, 0.012, 0.04))
		sm.set_shader_parameter("hor_col", Color(0.06, 0.08, 0.15))
		sm.set_shader_parameter("ground_col", Color(0.02, 0.02, 0.03))
		sm.set_shader_parameter("cloud_col", Color(0.12, 0.13, 0.17))
		sm.set_shader_parameter("clouds", 0.25 if not rain else 0.9)
		sm.set_shader_parameter("stars", 0.0 if rain else 0.9)
		amb = Color(0.45, 0.5, 0.62)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	# 3.3: ortam ışığı kısmen gökyüzünden (üst mavi, alt zemin): düz, karikatür gölgelendirme yerine yön duygusu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55 if t != 2 else 0.25
	env.ambient_light_color = amb
	# 3.31: gölgede kalan yüzler ve formalar telefonda kararıyordu; dolaylı ışık arttı
	env.ambient_light_energy = [1.0, 1.05, 0.9][t] * (0.85 if rain else 1.0)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Sinematik ACES ton eşleme (konsol yayın görünümü): parlak alanlar doğal sıkışır, çim neon olmaz.
	# 3.34: renk olduğu gibi: videodaki yayın gibi parlak, eşit aydınlık (eski ACES + kontrast sahayı koyulaştırıyordu)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.fog_enabled = false
	env.adjustment_enabled = false
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	var fill := DirectionalLight3D.new()
	# 3.34: günün her saatinde aynı yönden tek ana ışık (sağ arkadan); gölgeler sola ve biraz öne düşer
	sun.rotation_degrees = Vector3([-40.0, -34.0, -40.0][t], 118.0, 0)
	sun.light_color = [Color(1.0, 0.97, 0.9), Color(1.0, 0.9, 0.78), Color(0.98, 0.99, 1.0)][t]
	sun.light_energy = [1.35, 1.25, 1.25][t] * (0.85 if rain else 1.0)
	fill.rotation_degrees = Vector3(-32, -20, 0)
	fill.light_color = Color(0.95, 0.97, 1.0)
	fill.light_energy = 0.75
	sun.shadow_enabled = real_sun_shadow(q)
	sun.shadow_opacity = 0.8 if t != 2 else 0.7
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0 if phone() else 95.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # tek gölge geçişi (telefonda deri hesaplı oyuncular iki kez çizilmesin)
	root.add_child(sun)
	root.add_child(fill)
	# 3.3: çatı gölgesi için güneş yönü (ışık -Z yönünde gider; güneşe doğru +Z)
	var to_sun := Basis.from_euler(sun.rotation).z.normalized()
	var roof_k := 0.0      # 3.34: sahada çatı gölgesi yok
	RenderingServer.global_shader_parameter_set("sun_g", Vector4(to_sun.x, to_sun.y, to_sun.z, roof_k))
	out["sun"] = sun
	out["env"] = env

static func _pitch(root: Node3D, q: int) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(A0 * 2.0 + 2.0, B0 * 2.0 + 60.0)      # 3.34: yakın tribün oyunda gizli, çim kameranın altına uzanır
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pitch_wet.gdshader" if rain else "res://shaders/pitch.gdshader")
	saha_renk(mat)
	mat.set_shader_parameter("wet", 0.85 if rain else 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mat

## Çim renkleri (ekranda görülen sRGB): saha ve oyuncu gölgesi aynı değerleri kullanır
static func saha_renk(mat: ShaderMaterial) -> void:
	var t := tod()
	mat.set_shader_parameter("cim", load("res://assets/saha/cim.png"))
	mat.set_shader_parameter("saha", load("res://assets/saha/saha.png"))
	var k := 0.84 if rain else 1.0
	mat.set_shader_parameter("acik", ([Color(0.43, 0.655, 0.275), Color(0.425, 0.61, 0.27), Color(0.404, 0.63, 0.267)][t] as Color) * k)
	mat.set_shader_parameter("koyu", ([Color(0.335, 0.54, 0.215), Color(0.335, 0.505, 0.21), Color(0.318, 0.522, 0.21)][t] as Color) * k)
	var c: Color = fan_colors[0] if fan_colors.size() > 0 else Color(0.6, 0.1, 0.34)
	mat.set_shader_parameter("hali", c.lerp(Color(0.3, 0.3, 0.34), 0.25).darkened(0.12))

static func _goal(root: Node3D, side: float) -> ShaderMaterial:
	var white := _m(Color(0.97, 0.97, 0.97), 0.25, 0.15)
	var x: float = side * HX
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.06
	post_mesh.bottom_radius = 0.06
	post_mesh.height = GOAL_H + 0.06
	post_mesh.radial_segments = 14
	for z in [-GOAL_W, GOAL_W]:
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.position = Vector3(x, (GOAL_H + 0.06) * 0.5, z)
		post.material_override = white
		root.add_child(post)
	var bar := MeshInstance3D.new()
	var cb := CylinderMesh.new()
	cb.top_radius = 0.06
	cb.bottom_radius = 0.06
	cb.height = GOAL_W * 2 + 0.12
	cb.radial_segments = 14
	bar.mesh = cb
	bar.rotation_degrees.x = 90
	bar.position = Vector3(x, GOAL_H, 0)
	bar.material_override = white
	root.add_child(bar)
	# arka çerçeve (ince, koyu)
	var frame := Geo.new()
	var bx: float = x + side * GOAL_D
	for z in [-GOAL_W, GOAL_W]:
		frame.box(Vector3(bx, GOAL_H * 0.5, z), Vector3(0.025, GOAL_H * 0.5, 0.025))
		frame.box(Vector3(x + side * GOAL_D * 0.5, 0.025, z), Vector3(GOAL_D * 0.5, 0.025, 0.025))
		frame.box(Vector3(x + side * GOAL_D * 0.5, GOAL_H - 0.02, z), Vector3(GOAL_D * 0.5, 0.02, 0.02))
	frame.box(Vector3(bx, GOAL_H - 0.02, 0), Vector3(0.02, 0.02, GOAL_W))
	frame.box(Vector3(bx, 0.025, 0), Vector3(0.025, 0.025, GOAL_W))
	frame.instance(root, _m(Color(0.75, 0.76, 0.78), 0.4, 0.5), true)
	# ağ: ince bölünmüş yüzeyler (şişkinlik için)
	var net := Geo.new()
	var nz := 12
	var ny := 5
	for i in nz:
		var z0 := -GOAL_W + GOAL_W * 2.0 * float(i) / nz
		var z1 := -GOAL_W + GOAL_W * 2.0 * float(i + 1) / nz
		for j in ny:
			var y0 := GOAL_H * float(j) / ny
			var y1 := GOAL_H * float(j + 1) / ny
			net.quad(Vector3(bx, y0, z0), Vector3(bx, y0, z1), Vector3(bx, y1, z1), Vector3(bx, y1, z0), Vector3(-side, 0, 0))
		for j in 4:
			var x0: float = x + side * GOAL_D * float(j) / 4.0
			var x1: float = x + side * GOAL_D * float(j + 1) / 4.0
			net.quad(Vector3(x0, GOAL_H, z0), Vector3(x1, GOAL_H, z0), Vector3(x1, GOAL_H, z1), Vector3(x0, GOAL_H, z1), Vector3.DOWN)
	for z in [-GOAL_W, GOAL_W]:
		for j in 4:
			var x0: float = x + side * GOAL_D * float(j) / 4.0
			var x1: float = x + side * GOAL_D * float(j + 1) / 4.0
			for k in ny:
				var y0 := GOAL_H * float(k) / ny
				var y1 := GOAL_H * float(k + 1) / ny
				net.quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3(0, 0, -signf(z)))
	var nm := ShaderMaterial.new()
	nm.shader = load("res://shaders/net.gdshader")
	nm.set_shader_parameter("side", side)
	nm.set_shader_parameter("goal_x", x)
	nm.set_shader_parameter("light_k", [1.0, 0.86, 0.72][tod()])
	net.instance(root, nm, false)
	return nm

# ------------------------------------------------------------------ tribünler
static func _bowl(root: Node3D, q: int, out: Dictionary) -> void:
	var t := tod()
	var night_like := t == 2
	var home_a: Color = fan_colors[0] if fan_colors.size() > 0 else Color(0.1, 0.2, 0.6)
	var home_b: Color = fan_colors[1] if fan_colors.size() > 1 else Color(0.9, 0.9, 0.9)
	var away_a: Color = fan_colors[2] if fan_colors.size() > 2 else Color(0.7, 0.1, 0.1)
	var away_b: Color = fan_colors[3] if fan_colors.size() > 3 else Color(0.1, 0.1, 0.1)
	# 3.3: koyu beton (açık gri basamaklar boş koltukları oyuncak gibi parlatıyordu)
	var concrete := Color(0.3, 0.31, 0.34) if not night_like else Color(0.22, 0.23, 0.26)
	var gt := Geo.new()       # basamaklar
	var gr := Geo.new()       # koltuk yüzleri
	var gw := Geo.new()       # duvarlar
	var nl := _loop_n()
	var tiers := [[0.0, 1.2, LT_ROWS, 0.8, 0.4], [13.0, 9.4, UT_ROWS, 0.85, 0.56]]
	var rows_info := []
	for ti in 2:
		var T: Array = tiers[ti]
		for i in int(T[2]):
			var d: float = T[0] + i * T[3]
			var y: float = T[1] + i * T[4]
			var pin := _loop(d)
			var pout := _loop(d + T[3])
			var s := 0.0
			for j in pin.size() - 1:
				if pin[j].distance_to(pin[j + 1]) < 0.001:
					continue
				gt.quad(_v3(pin[j], y), _v3(pin[j + 1], y), _v3(pout[j + 1], y), _v3(pout[j], y), Vector3.UP)
				var L := pout[j].distance_to(pout[j + 1])
				var nn := -(nl[j] + nl[j + 1]).normalized()
				gr.quad(_v3(pout[j], y), _v3(pout[j + 1], y), _v3(pout[j + 1], y + T[4]), _v3(pout[j], y + T[4]), Vector3(nn.x, 0, nn.y), s / SEAT, (s + L) / SEAT, 0.0, 1.0)
				s += L
			rows_info.append([d + float(T[3]) * 0.4, y, ti])
	# alt tribün ön duvarı, ara geçit, üst tribün ön yüzü, en üst geçit
	_band(gw, 0.0, -0.1, 2.27)
	_ring(gt, LT_ROWS * 0.8, 13.0, 1.2 + LT_ROWS * 0.4, 1.2 + LT_ROWS * 0.4)
	_band(gw, 13.0, 1.2 + LT_ROWS * 0.4, 9.4)
	var top_y := 9.4 + UT_ROWS * 0.56
	var top_d := 13.0 + UT_ROWS * 0.85
	_ring(gt, top_d, 29.0, top_y, top_y)
	var stand_mat := ShaderMaterial.new()
	stand_mat.shader = load("res://shaders/stand.gdshader")
	stand_mat.set_shader_parameter("atlas", load("res://assets/saha/seyirci.png"))
	stand_mat.set_shader_parameter("seat_a", home_a.darkened(0.35).lerp(Color(0.2, 0.2, 0.22), 0.25))
	stand_mat.set_shader_parameter("seat_b", home_b.darkened(0.25))
	stand_mat.set_shader_parameter("concrete", concrete)
	# 3.6: kartı olmayan koltuklarda oturan seyirci (ek geometri yok)
	stand_mat.set_shader_parameter("fill", [0.97, 0.98, 0.98][q])
	stand_mat.set_shader_parameter("fan_a", home_a)
	stand_mat.set_shader_parameter("fan_b", home_b)
	stand_mat.set_shader_parameter("away_a", away_a)
	stand_mat.set_shader_parameter("away_b", away_b)
	stand_mat.set_shader_parameter("away_x", -(A0 - 3.0))
	stand_mat.set_shader_parameter("light_k", [0.72, 0.62, 0.6][t])
	gr.instance(root, stand_mat)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/basamak.gdshader")
	bm.set_shader_parameter("merdiven", home_a.lerp(Color(0.62, 0.68, 0.74), 0.7))
	gt.instance(root, bm)
	gw.instance(root, _m(Color(0.05, 0.06, 0.09), 0.8))
	# tribün şerit ekranı (iki kat arası)
	var rib := Geo.new()
	_band(rib, 12.97, 7.62, 8.98, true, 0.25)
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/board.gdshader")
	rmat.set_shader_parameter("c1", home_a)
	rmat.set_shader_parameter("c2", home_b)
	rmat.set_shader_parameter("style", 1.0)
	rmat.set_shader_parameter("speed", 0.12)
	rmat.set_shader_parameter("bright", 0.85 if t == 0 else 1.5)
	rib.instance(root, rmat)
	out["ribbon"] = rmat
	# VIP camları (en üst sıra ile çatı arası)
	var vip := Geo.new()
	_band(vip, 29.0, top_y, 23.4, true, 0.5)
	var vm := ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float lit = 0.4;
void fragment(){
	vec2 g = vec2(UV.x, UV.y * 3.0);
	vec2 c = floor(g);
	vec2 f = fract(g);
	float frame = step(0.06, f.x) * step(f.x, 0.94) * step(0.12, f.y) * step(f.y, 0.88);
	float on = step(0.45, fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453));
	ALBEDO = mix(vec3(0.05, 0.06, 0.08), vec3(0.08, 0.12, 0.18), frame);
	METALLIC = 0.6;
	ROUGHNESS = 0.18;
	EMISSION = vec3(1.0, 0.82, 0.55) * frame * on * lit;
}
"""
	vm.shader = vs
	vm.set_shader_parameter("lit", [0.15, 0.4, 0.45][t])
	vip.instance(root, vm)
	_crowd(root, q, rows_info, out, home_a, home_b, away_a, away_b)

static func _crowd(root: Node3D, q: int, rows_info: Array, out: Dictionary, home_a: Color, home_b: Color, away_a: Color, away_b: Color) -> void:
	var density: float = [0.35, 0.6, 0.78][q]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var nl := _loop_n()
	# 3.3: gündelik giysiler (koyu mont, kot, gri, bej, beyaz) ağırlıklı; takım rengi oranı daha az
	var palette := [Color(0.82, 0.82, 0.8), Color(0.07, 0.07, 0.08), Color(0.24, 0.25, 0.29), Color(0.42, 0.36, 0.28), Color(0.16, 0.24, 0.4),
		Color(0.45, 0.13, 0.13), Color(0.12, 0.2, 0.14), Color(0.55, 0.5, 0.42), Color(0.1, 0.12, 0.2), Color(0.35, 0.35, 0.36)]
	var buf := PackedFloat32Array()
	var n := 0
	for R in rows_info:
		var ti: int = R[2]
		if q == 0 and ti == 1 and rng.randf() < 0.35:
			continue
		var p := _loop(R[0])
		var y: float = R[1]
		for j in p.size() - 1:
			var a := p[j]
			var b := p[j + 1]
			var L := a.distance_to(b)
			if L < 0.01:
				continue
			var cnt := int(L / SEAT)
			for k in cnt:
				if rng.randf() > density:
					continue
				var f := (float(k) + 0.5) / float(cnt)
				var pos := a.lerp(b, f)
				if _aisle(pos.x, pos.y):
					continue
				var nrm := nl[j].lerp(nl[j + 1], f).normalized()
				var z := Vector3(-nrm.x, 0, -nrm.y)
				var x := Vector3(z.z, 0, -z.x)
				var away := pos.x < -(A0 - 3.0) and absf(pos.y) < 26.0
				var col: Color
				var r := rng.randf()
				if away:
					col = away_a if r < 0.55 else (away_b if r < 0.68 else palette[rng.randi() % palette.size()])
				else:
					col = home_a if r < 0.42 else (home_b if r < 0.52 else palette[rng.randi() % palette.size()])
				col = col * rng.randf_range(0.66, 1.0)
				var o := Vector3(pos.x, y - 0.06, pos.y)
				buf.append_array([x.x, 0.0, z.x, o.x, x.y, 1.0, z.y, o.y, x.z, 0.0, z.z, o.z,
					col.r, col.g, col.b, 1.0, rng.randf(), rng.randf(), rng.randf(), 1.0 if away else 0.0])
				n += 1
	# saha görevlileri: iki pano sırası arasında sarı yelekliler, köşelerde turuncu
	var gor := PackedFloat32Array()
	for x in range(-48, 49, 12):
		gor.append_array([1.0, 0.0, 0.0, x + rng.randf_range(-1.5, 1.5), 0.0, 1.0, 0.0, 0.66, 0.0, 0.0, 1.0, -HZ - 5.7, 0.98, 0.8, 0.08, 1.0, rng.randf(), rng.randf() * 0.9, 0.0, 0.0])
	for sx in [-1.0, 1.0]:
		for z in range(-26, 34, 10):
			gor.append_array([0.0, 0.0, -sx, sx * (HX + 5.6), 0.0, 1.0, 0.0, 0.5, sx, 0.0, 0.0, z + rng.randf_range(-1.5, 1.5), 0.98, 0.42, 0.12, 1.0, rng.randf(), rng.randf() * 0.9, 0.0, 0.0])
	# yedek kulübesindeki oyuncular da kart olarak (takım renginde)
	var yk := PackedFloat32Array()
	for side in 2:
		var cx := -10.0 if side == 0 else 10.0
		for k in 7:
			var col2: Color = home_a if side == 0 else away_a
			yk.append_array([-1.0, 0.0, 0.0, cx - 2.7 + k * 0.9, 0.0, 1.0, 0.0, 0.12, 0.0, 0.0, -1.0, HZ + 3.25,
				col2.r, col2.g, col2.b, 1.0, rng.randf(), rng.randf(), 0.0, float(side)])
	# 3.33: karışık sıra: akıcılık için seyirci azaltılınca (ilk n kart çizilir) boşluklar tribüne dağılır
	# 3.34: yakın tribünün seyircisi ayrı ağda (oyun kamerasında hiç işlenmez)
	var uz := []
	var yn := []
	for i in n:
		(yn if buf[i * 20 + 11] > HZ + 4.0 else uz).append(i)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/crowd.gdshader")
	cm.set_shader_parameter("atlas", load("res://assets/saha/seyirci.png"))
	cm.set_shader_parameter("light_k", [0.72, 0.62, 0.6][tod()])
	var mms := []
	for k in 2:
		var sira: Array = uz if k == 0 else yn
		for i in range(sira.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t: int = sira[i]
			sira[i] = sira[j]
			sira[j] = t
		var kar := PackedFloat32Array(gor if k == 0 else yk)
		for i in sira:
			kar.append_array(buf.slice(i * 20, i * 20 + 20))
		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 1.15)
		qm.center_offset = Vector3(0, 0.575, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = qm
		mm.instance_count = kar.size() / 20
		mm.buffer = kar
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = cm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		mms.append(mm)
		if k == 1:
			out.yakin.append(mmi)
	out["crowd"] = cm
	out["fans"] = n
	out["fans_mm"] = mms
	# 3.34: direkli büyük bayraklar, tek çizim: renk = zemin, INSTANCE_CUSTOM: rgb = desen rengi, a = evre + desen
	var fm := ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = """
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
uniform float excite = 0.3;
varying vec4 z1;
varying vec3 z2;
varying float ds;
varying float gol;
void vertex(){
	z1 = COLOR; z2 = INSTANCE_CUSTOM.rgb;
	float ph = fract(INSTANCE_CUSTOM.a) * 6.2831853;
	ds = floor(INSTANCE_CUSTOM.a);
	float a = sin(TIME * (1.1 + excite * 1.6) + ph) * (0.34 + excite * 0.3);
	gol = 0.8;
	if (UV.x >= 0.0) {
		float w = UV.x;
		float d = sin(TIME * (4.0 + excite * 4.0) - w * 6.5 + ph);
		VERTEX.z += d * 0.24 * w;
		VERTEX.y += -0.16 * w * w + sin(TIME * 2.3 + w * 3.0 + ph) * 0.07 * w;
		gol = 0.78 + 0.2 * cos(TIME * (4.0 + excite * 4.0) - w * 6.5 + ph) * w;
	}
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}
void fragment(){
	vec3 c = vec3(0.75);
	if (UV.x >= 0.0) {
		vec2 p = UV - 0.5;
		float k = 0.0;
		if (ds < 0.5) k = step(0.5, fract(UV.y * 2.0 + 0.25));
		else if (ds < 1.5) k = step(0.0, p.x * 0.7 + p.y);
		else if (ds < 2.5) { float r = length(p * vec2(1.5, 1.0)); k = step(0.2, r) * step(r, 0.32) + step(r, 0.1); }
		else k = step(abs(abs(p.x) * 0.9 + p.y), 0.14);
		c = mix(z1.rgb, z2, k) * gol;
	}
	ALBEDO = c * 0.85;
}
"""
	fm.shader = fs
	var fg := Geo.new()
	fg.quad(Vector3(-0.025, 0, 0), Vector3(0.025, 0, 0), Vector3(0.025, 3.9, 0), Vector3(-0.025, 3.9, 0), Vector3.BACK, -1.0, -1.0)
	for i in 8:
		fg.quad(Vector3(2.6 * i / 8.0, 2.2, 0), Vector3(2.6 * (i + 1) / 8.0, 2.2, 0), Vector3(2.6 * (i + 1) / 8.0, 3.85, 0), Vector3(2.6 * i / 8.0, 3.85, 0), Vector3.BACK, i / 8.0, (i + 1) / 8.0)
	var fb := PackedFloat32Array()
	var fn := 0
	var uz_bayrak: int = [12, 18, 24][q]
	for i in uz_bayrak + [6, 14, 26][q]:
		var o3: Vector3
		if i < uz_bayrak:      # uzak kenarın alt sıraları: oyun kamerasında görünen bayraklar
			var sr: int = 1 + (i * 5) % 7
			o3 = Vector3(-54.0 + 108.0 * (i + 0.5) / uz_bayrak + rng.randf_range(-1.5, 1.5), 1.2 + sr * 0.4, -B0 - sr * 0.8 - 0.3)
		else:
			var R2: Array = rows_info[rng.randi() % rows_info.size()]
			var p2 := _loop(R2[0])
			var j2 := rng.randi() % (p2.size() - 1)
			var pos2 := p2[j2].lerp(p2[j2 + 1], rng.randf())
			o3 = Vector3(pos2.x, float(R2[1]), pos2.y)
			if o3.z > HZ + 4.0:
				continue
		var yon := atan2(-o3.x, -o3.z) if absf(o3.x) > A0 - 2.0 else 0.0
		var bs := Basis(Vector3.UP, yon) * Basis.from_scale(Vector3(-1.0 if rng.randf() < 0.5 else 1.0, 1, 1) * rng.randf_range(0.8, 1.15))
		var dep := o3.x < -(A0 - 3.0)
		var ca := away_a if dep else home_a
		var cb := away_b if dep else home_b
		if rng.randf() < 0.4:
			var tmp := ca
			ca = cb
			cb = tmp
		fb.append_array([bs.x.x, bs.y.x, bs.z.x, o3.x, bs.x.y, bs.y.y, bs.z.y, o3.y, bs.x.z, bs.y.z, bs.z.z, o3.z, ca.r, ca.g, ca.b, 1.0, cb.r, cb.g, cb.b, float(rng.randi() % 4) + rng.randf() * 0.95])
		fn += 1
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.use_custom_data = true
	fg.st.index()
	fmm.mesh = fg.st.commit()
	fmm.instance_count = fn
	fmm.buffer = fb
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fmm
	fmi.material_override = fm
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fmi.extra_cull_margin = 3.0
	root.add_child(fmi)
	out["flagmat"] = fm

static func _roof(root: Node3D, q: int, out: Dictionary) -> void:
	var t := tod()
	var y_top := func(d: float) -> float: return 23.2 + (d - 8.5) * 0.06
	var top := Geo.new()
	var under := Geo.new()
	var beams := Geo.new()
	_ring(top, 8.5, 31.0, y_top.call(8.5), y_top.call(31.0), false)
	_ring(under, 8.5, 31.0, y_top.call(8.5) - 1.1, y_top.call(31.0) - 1.1, false)
	_band(under, 8.5, y_top.call(8.5) - 1.7, y_top.call(8.5) + 0.05)
	_band(under, 31.0, 0.0, y_top.call(31.0), false)
	var a := _loop(8.5)
	var b := _loop(31.0)
	for j in a.size() - 1:
		if j % 2 == 1 or a[j].distance_to(a[j + 1]) < 0.001:
			continue
		var dir := (b[j] - a[j]).normalized()
		var side := Vector2(-dir.y, dir.x) * 0.22
		var y0: float = y_top.call(8.5) - 1.1
		var y1: float = y_top.call(31.0) - 1.1
		beams.quad(_v3(a[j] + side, y0), _v3(b[j] + side, y1), _v3(b[j] + side, y1 - 0.9), _v3(a[j] + side, y0 - 0.7), Vector3(side.x, 0, side.y).normalized())
		beams.quad(_v3(a[j] - side, y0), _v3(b[j] - side, y1), _v3(b[j] - side, y1 - 0.9), _v3(a[j] - side, y0 - 0.7), -Vector3(side.x, 0, side.y).normalized())
		beams.quad(_v3(a[j] - side, y0 - 0.7), _v3(b[j] - side, y1 - 0.9), _v3(b[j] + side, y1 - 0.9), _v3(a[j] + side, y0 - 0.7), Vector3.DOWN)
	top.instance(root, _m(Color(0.86, 0.88, 0.9) if t == 0 else Color(0.5, 0.52, 0.56), 0.45, 0.3))
	under.instance(root, _m(Color(0.16, 0.17, 0.2), 0.7, 0.2))
	beams.instance(root, _m(Color(0.32, 0.33, 0.36), 0.5, 0.5))
	# ışık şeridi (projektörler çatı kenarında)
	var strip := Geo.new()
	_band(strip, 8.45, y_top.call(8.5) - 1.68, y_top.call(8.5) - 1.12)
	var lamp := _emit(Color(1.0, 0.97, 0.9), [0.6, 4.0, 7.5][t])
	strip.instance(root, lamp)

## Saha kenarı panoları (basılı reklam atlası) ve tribün önü LED şeridi: iki katlı, tek çizimlik ağlar.
static func _pano_mat(sira: float, akis := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pano.gdshader")
	m.set_shader_parameter("atlas", load("res://assets/saha/pano.png"))
	m.set_shader_parameter("sira", sira)
	m.set_shader_parameter("sonra", sira)
	m.set_shader_parameter("akis", akis)
	return m

static func _boards(root: Node3D, out: Dictionary) -> void:
	var on := _pano_mat(0.0)
	var led := _pano_mat(5.0, 0.035)
	var arka := _m(Color(0.06, 0.065, 0.08), 0.8)
	const PH := 1.15
	for yan in [-1.0, 0.0, 1.0]:          # uzak kenar, kale arkaları, yakın kenar
		var g := Geo.new()
		var k := Geo.new()
		if yan != 0.0:
			var z: float = yan * (HZ + 4.0)
			var x0 := HX + 1.5
			# yazı sahadan bakınca soldan sağa okunur; pano hafif geriye yatık
			g.quad(Vector3(yan * x0, 0.03, z), Vector3(-yan * x0, 0.03, z), Vector3(-yan * x0, PH, z + yan * 0.16), Vector3(yan * x0, PH, z + yan * 0.16), Vector3(0, 0.1, -yan).normalized(), 0.0, x0 * 2.0 / 16.0, 1.0, 0.0)
			k.quad(Vector3(-x0, PH, z + yan * 0.16), Vector3(x0, PH, z + yan * 0.16), Vector3(x0, 0.0, z + yan * 0.5), Vector3(-x0, 0.0, z + yan * 0.5), Vector3(0, 0.4, yan).normalized())
		else:
			for s in [-1.0, 1.0]:
				var x: float = s * (HX + 3.6)
				g.quad(Vector3(x, 0.03, -s * 28.0), Vector3(x, 0.03, s * 28.0), Vector3(x + s * 0.16, PH, s * 28.0), Vector3(x + s * 0.16, PH, -s * 28.0), Vector3(-s, 0.1, 0).normalized(), 0.0, 3.5, 1.0, 0.0)
				k.quad(Vector3(x + s * 0.16, PH, -28.0), Vector3(x + s * 0.16, PH, 28.0), Vector3(x + s * 0.5, 0.0, 28.0), Vector3(x + s * 0.5, 0.0, -28.0), Vector3(s, 0.4, 0).normalized())
		var a := g.instance(root, on)
		var b := k.instance(root, arka)
		if yan > 0.0:
			out.yakin.append(a)
			out.yakin.append(b)
	var lg := Geo.new()
	_band(lg, -0.03, 2.25, 0.85, true, 1.0 / 18.0)
	lg.instance(root, led)
	out["boards"] = [on, led]
	out["pano"] = on

## Sahaya düşmüş konfeti: tek çizimde yüzlerce küçük renkli kâğıt (gölgesiz, ışıksız)
static func _konfeti(root: Node3D, out: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var renk := [Color(0.95, 0.25, 0.25), Color(0.25, 0.85, 0.5), Color(0.3, 0.55, 1.0), Color(0.95, 0.95, 0.95)]
	if fan_colors.size() > 1:
		renk[0] = (fan_colors[0] as Color).lightened(0.25)
		renk[1] = (fan_colors[1] as Color)
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.17, 0.09)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = qm
	mm.instance_count = 700
	for i in 700:
		# çoğu kale önlerinde ve uzak taç boyunca
		var p := Vector3(r.randf_range(-HX, HX), 0.02, r.randf_range(-HZ, HZ))
		if i % 10 < 5:
			p = Vector3((1.0 if i % 2 == 0 else -1.0) * (HX + 3.0 - absf(r.randfn(0.0, 9.0))), 0.02, r.randfn(-8.0, 17.0))
		elif i % 10 < 8:
			p.z = -HZ - 3.0 + absf(r.randfn(0.0, 8.0))
		p.x = clampf(p.x, -HX - 3.2, HX + 3.2)
		p.z = clampf(p.z, -HZ - 3.2, HZ + 3.2)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.2)), p))
		mm.set_instance_color(i, renk[r.randi() % 4])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	out["konfeti"] = mi

## Tribün meşaleleri: turuncu ve takım renginde yükselen duman (birkaç yumuşak levha)
static func _duman(root: Node3D, out: Dictionary) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D cim : filter_linear_mipmap, repeat_enable;
uniform vec3 renk : source_color = vec3(1.0, 0.5, 0.2);
uniform float evre = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 0.06 + evre;
	float n = texture(cim, vec2(p.x * 0.24 + evre, UV.y * 0.2 + t)).r * 0.65 + texture(cim, vec2(p.x * 0.6 - t * 0.3, UV.y * 0.5 + t * 1.6)).r * 0.35;
	float g = mix(0.05, 0.42, pow(p.y, 0.7));
	float x = abs(p.x + (n - 0.5) * 0.35 * p.y - 0.12 * p.y) / g;
	float a = (1.0 - smoothstep(0.25, 1.0, x)) * smoothstep(0.0, 0.04, p.y) * (1.0 - smoothstep(0.45, 1.0, p.y)) * smoothstep(0.3, 0.62, n + 0.12);
	float ates = exp(-(p.x * p.x * 900.0 + p.y * p.y * 260.0));
	ALBEDO = mix(renk * (0.55 + 0.7 * n), vec3(1.0, 0.86, 0.6), clamp(ates * 1.6, 0.0, 1.0));
	ALPHA = clamp(a * 0.62 + ates, 0.0, 0.95);
}
"""
	var q := QuadMesh.new()
	q.size = Vector2(7.0, 11.0)
	q.center_offset = Vector3(0, 5.5, 0)
	var c1: Color = fan_colors[0] if fan_colors.size() > 0 else Color(0.2, 0.4, 1.0)
	var i := 0
	for y in [Vector3(-46, 2.6, -B0 - 2.2), Vector3(-17, 3.0, -B0 - 3.0), Vector3(20, 2.6, -B0 - 2.2), Vector3(47, 3.0, -B0 - 3.0), Vector3(-A0 - 3.0, 3.0, -16), Vector3(A0 + 3.0, 3.0, -16)]:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("cim", load("res://assets/saha/cim.png"))
		m.set_shader_parameter("renk", Color(1.0, 0.48, 0.2) if i % 2 == 0 else c1.lerp(Color(0.8, 0.8, 0.85), 0.45))
		m.set_shader_parameter("evre", i * 0.37)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = y
		mi.extra_cull_margin = 6.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		i += 1

## Yayın kamerası ana tribünün önünde durur: yakın kenarın panoları, yedek kulübesi ve seyircisi oyunda çizilmez
static func yakin_goster(st: Dictionary, on: bool) -> void:
	for n in st.yakin:
		(n as Node3D).visible = on

static func _screens(root: Node3D, out: Dictionary) -> void:
	var screens := []
	for s in [-1.0, 1.0]:
		var x: float = s * (A0 + 8.0)
		var g := Geo.new()
		g.box(Vector3(x + s * 0.35, 19.2, 0), Vector3(0.3, 3.2, 7.6))
		g.instance(root, _m(Color(0.04, 0.045, 0.05), 0.4, 0.4))
		var face := Geo.new()
		face.quad(Vector3(x - s * 0.0, 16.3, -7.2), Vector3(x, 16.3, 7.2), Vector3(x, 22.1, 7.2), Vector3(x, 22.1, -7.2), Vector3(-s, 0, 0))
		face.instance(root, _emit(Color(0.02, 0.05, 0.14), 1.0))
		var l1 := Label3D.new()
		l1.font_size = 220
		l1.pixel_size = 0.012
		l1.outline_size = 0
		l1.modulate = Color(1.6, 1.6, 1.6)
		l1.position = Vector3(x - s * 0.06, 20.2, 0)
		l1.rotation.y = -s * PI * 0.5
		l1.text = "%s 0 - 0 %s" % [team_names[0], team_names[1]]
		root.add_child(l1)
		var l2 := Label3D.new()
		l2.font_size = 160
		l2.pixel_size = 0.012
		l2.outline_size = 0
		l2.modulate = Color(1.5, 1.3, 0.3)
		l2.position = Vector3(x - s * 0.06, 17.6, 0)
		l2.rotation.y = -s * PI * 0.5
		l2.text = "00:00"
		root.add_child(l2)
		screens.append([l1, l2])
	out["screens"] = screens

static func _flags(root: Node3D, out: Dictionary) -> void:
	var pole := _m(Color(0.95, 0.95, 0.9), 0.4)
	var pm := CylinderMesh.new()
	pm.top_radius = 0.02
	pm.bottom_radius = 0.025
	pm.height = 1.5
	pm.radial_segments = 8
	var fm := ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float w = UV.x;
	VERTEX.z += sin(TIME * 6.0 + w * 6.0) * 0.06 * w;
}
void fragment(){
	ALBEDO = mix(vec3(1.0, 0.85, 0.05), vec3(0.95, 0.2, 0.1), step(0.5, fract(UV.x * 2.0 + UV.y * 2.0)));
}
"""
	fm.shader = fs
	var flag := PlaneMesh.new()
	flag.size = Vector2(0.42, 0.3)
	flag.subdivide_width = 6
	flag.orientation = PlaneMesh.FACE_Z
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := MeshInstance3D.new()
			p.mesh = pm
			p.material_override = pole
			p.position = Vector3(sx * HX, 0.75, sz * HZ)
			root.add_child(p)
			var f := MeshInstance3D.new()
			f.mesh = flag
			f.material_override = fm
			f.position = Vector3(sx * HX + 0.21, 1.33, sz * HZ)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(f)

static func _dugouts(root: Node3D, out: Dictionary) -> void:
	var shell := Geo.new()
	var glass := Geo.new()
	for x in [-10.0, 10.0]:
		var z0 := HZ + 2.7
		shell.box(Vector3(x, 0.06, z0 + 0.7), Vector3(3.6, 0.06, 0.9))
		shell.box(Vector3(x, 0.32, z0 + 1.15), Vector3(3.5, 0.08, 0.3))
		shell.box(Vector3(x, 1.0, z0 + 1.55), Vector3(3.6, 1.0, 0.06))
		shell.box(Vector3(x - 3.6, 1.0, z0 + 0.8), Vector3(0.05, 1.0, 0.8))
		shell.box(Vector3(x + 3.6, 1.0, z0 + 0.8), Vector3(0.05, 1.0, 0.8))
		glass.quad(Vector3(x - 3.6, 2.0, z0 + 1.55), Vector3(x + 3.6, 2.0, z0 + 1.55), Vector3(x + 3.6, 2.15, z0 - 0.1), Vector3(x - 3.6, 2.15, z0 - 0.1), Vector3.UP)
	out.yakin.append(shell.instance(root, _m(Color(0.12, 0.14, 0.2), 0.5, 0.3)))
	var gm := _m(Color(0.6, 0.75, 0.9, 0.35), 0.1)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.yakin.append(glass.instance(root, gm))

# ------------------------------------------------------------------ çalışma anı
static func tick(st: Dictionary, delta: float) -> void:
	if st.is_empty():
		return
	st.t += delta
	st.ad_t += delta
	# reklam değişimi: 14 sn'de bir yeni sıra yandan girer
	if st.has("pano") and st.ad_t > 14.0:
		var g: float = (st.ad_t - 14.0) / 0.7
		var pm: ShaderMaterial = st.pano
		var sr: int = st.get("pano_sira", 0)
		if g >= 1.0:
			sr = (sr + 1) % 5
			st["pano_sira"] = sr
			st.ad_t = 0.0
			pm.set_shader_parameter("sira", float(sr))
			pm.set_shader_parameter("gecis", 0.0)
		else:
			pm.set_shader_parameter("sonra", float((sr + 1) % 5))
			pm.set_shader_parameter("gecis", g)
	if st.has("nets"):
		for k in 2:
			var a: float = st.net_amp[k]
			if a > 0.001:
				a *= exp(-2.2 * delta)
				st.net_amp[k] = a
				var wob := a * (0.75 + 0.25 * cos(st.t * 18.0))
				(st.nets[k] as ShaderMaterial).set_shader_parameter("hit_amp", wob)
	if st.flash > 0.0:
		st.flash = maxf(0.0, st.flash - delta * 0.25)
		for m in st.boards:
			(m as ShaderMaterial).set_shader_parameter("flash", minf(st.flash, 1.0))
		(st.ribbon as ShaderMaterial).set_shader_parameter("flash", minf(st.flash, 1.0))

static func net_hit(st: Dictionary, pos: Vector3, power: float) -> void:
	if st.is_empty():
		return
	var k := 0 if pos.x < 0.0 else 1
	(st.nets[k] as ShaderMaterial).set_shader_parameter("hit_pos", pos)
	st.net_amp[k] = clampf(power, 0.1, 0.55)

static func goal_flash(st: Dictionary, col: Color) -> void:
	if st.is_empty():
		return
	st.flash = 1.6
	for m in st.boards:
		(m as ShaderMaterial).set_shader_parameter("flash_col", col)
	(st.ribbon as ShaderMaterial).set_shader_parameter("flash_col", col)

static func set_screens(st: Dictionary, top: String, bottom: String) -> void:
	if st.is_empty() or not st.has("screens"):
		return
	for s in st.screens:
		(s[0] as Label3D).text = top
		(s[1] as Label3D).text = bottom

## Yağmur: kamerayı izleyen parçacık kutusu.
static func make_rain(q: int) -> Node3D:
	var p := GPUParticles3D.new()
	p.amount = [600, 1400, 2600][clampi(q, 0, 2)]
	p.lifetime = 0.9
	p.preprocess = 1.0
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -12, 0)
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.018, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.85, 0.95, 0.28)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	# 3.33: objektife yapışan kalın çizgiler olmasın
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 5.0
	m.distance_fade_max_distance = 11.0
	qm.material = m
	p.draw_pass_1 = qm
	p.position = Vector3(0, 8, -10)
	return p
