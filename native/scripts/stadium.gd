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
const PANO_D := -3.3          # LED pano halkası (tribün duvarından sahaya doğru)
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

## Koyulaştırma çarpanı: Mobile/Vulkan gölgelendiricileri doğrusal ışıkta, OpenGL sRGB'de çarpar; ekranda aynı koyuluk için
static func koyult(k: float) -> float:
	return k if RenderingServer.get_current_rendering_method() == "gl_compatibility" else pow(k, 1.9)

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
	env.ambient_light_energy = [0.94, 0.99, 0.86][t] * (0.85 if rain else 1.0)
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
	sun.rotation_degrees = Vector3([-55.0, -43.0, -52.0][t], 118.0, 0)
	sun.light_color = [Color(1.0, 0.97, 0.9), Color(1.0, 0.9, 0.78), Color(0.98, 0.99, 1.0)][t]
	sun.light_energy = [1.31, 1.26, 1.26][t] * (0.85 if rain else 1.0)
	fill.rotation_degrees = Vector3(-32, -20, 0)
	fill.light_color = Color(0.86, 0.92, 1.0) if t == 2 else Color(0.95, 0.975, 1.0)
	fill.light_energy = 0.84 if t == 2 else 0.59
	sun.shadow_enabled = real_sun_shadow(q)
	sun.shadow_opacity = 0.8 if t != 2 else 0.7
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0 if phone() else 95.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # tek gölge geçişi (telefonda deri hesaplı oyuncular iki kez çizilmesin)
	root.add_child(sun)
	root.add_child(fill)
	# 3.3: çatı gölgesi için güneş yönü (ışık -Z yönünde gider; güneşe doğru +Z)
	var to_sun := Basis.from_euler(sun.rotation).z.normalized()
	var roof_k: float = [0.61, 0.45, 0.0][t] * (0.26 if rain else 1.0)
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
	mat.set_shader_parameter("flood", [0.0, 0.46, 1.0][t])
	var k := 0.84 if rain else 1.0
	mat.set_shader_parameter("acik", ([Color(0.36, 0.493, 0.174), Color(0.337, 0.51, 0.179), Color(0.29, 0.50, 0.215)][t] as Color) * k)
	mat.set_shader_parameter("koyu", ([Color(0.263, 0.407, 0.127), Color(0.25, 0.421, 0.139), Color(0.218, 0.421, 0.171)][t] as Color) * k)
	mat.set_shader_parameter("koyuluk", koyult(0.5))      # yalnız oyuncu gölgesi okur
	mat.set_shader_parameter("dis", ([Color(0.265, 0.465, 0.18), Color(0.255, 0.425, 0.175), Color(0.17, 0.38, 0.182)][t] as Color) * k)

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
	_band(gw, 0.0, -0.1, 1.3)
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
	stand_mat.set_shader_parameter("light_k", koyult([0.93, 0.82, 0.74][t]))
	gr.instance(root, stand_mat)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/basamak.gdshader")
	bm.set_shader_parameter("merdiven", home_a.lerp(Color(0.62, 0.68, 0.74), 0.7))
	gt.instance(root, bm)
	# Tribün cephesi, derz, ızgara ve üst korkuluklar tek yüzeyde.
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/terrace.gdshader")
	dm.set_shader_parameter("light_gain", koyult([1.0, 0.84, 0.69][t]))
	gw.instance(root, dm)
	# tribün şerit ekranı (iki kat arası)
	var rib := Geo.new()
	_band(rib, 12.97, 7.62, 8.98, true, 0.25)
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/board.gdshader")
	rmat.set_shader_parameter("c1", home_a)
	rmat.set_shader_parameter("c2", home_b)
	rmat.set_shader_parameter("style", 1.0)
	rmat.set_shader_parameter("speed", 0.12)
	rmat.set_shader_parameter("bright", 0.78 if t == 0 else 0.90)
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

## Original compact human volume: tapered ring sections rather than a flat sprite.
## All sections share a surface and UV.x encodes body material/animation region.
static func _fan_piece(g: Geo, rings: Array, part: float, sides: int = 6) -> void:
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		var ca: Vector3 = a[0]
		var cb: Vector3 = b[0]
		for j in sides:
			var t0 := TAU * j / sides
			var t1 := TAU * (j + 1) / sides
			var c0 := Vector3(cos(t0), 0.0, sin(t0))
			var c1 := Vector3(cos(t1), 0.0, sin(t1))
			var p0 := ca + Vector3(c0.x * float(a[1]), 0.0, c0.z * float(a[2]))
			var p1 := ca + Vector3(c1.x * float(a[1]), 0.0, c1.z * float(a[2]))
			var p2 := cb + Vector3(c1.x * float(b[1]), 0.0, c1.z * float(b[2]))
			var p3 := cb + Vector3(c0.x * float(b[1]), 0.0, c0.z * float(b[2]))
			var nn := (c0 + c1).normalized()
			if k == 0: nn = (nn + Vector3.DOWN * 0.35).normalized()
			if k == rings.size() - 2: nn = (nn + Vector3.UP * 0.35).normalized()
			g.quad(p0, p1, p2, p3, nn, part, part, 0.0, 1.0)

static func _fan_volume() -> Mesh:
	var g := Geo.new()
	# 1.15m seated/half-standing silhouette; staff are scaled up using existing transforms.
	_fan_piece(g, [[Vector3(0, .33, 0), .115, .081], [Vector3(0, .47, 0), .155, .093], [Vector3(0, .68, 0), .178, .103], [Vector3(0, .79, 0), .103, .077]], 0.0)
	_fan_piece(g, [[Vector3(0, .76, 0), .052, .05], [Vector3(0, .86, 0), .045, .045]], 0.25)
	_fan_piece(g, [[Vector3(0, .82, .005), .035, .045], [Vector3(0, .90, .012), .078, .069], [Vector3(0, 1.01, .006), .085, .083], [Vector3(0, 1.10, 0), .039, .044], [Vector3(0, 1.115, 0), .006, .006]], 0.25, 8)
	_fan_piece(g, [[Vector3(0, 1.025, -.015), .084, .077], [Vector3(0, 1.09, -.012), .064, .062], [Vector3(0, 1.12, -.012), .008, .012]], 0.50, 8)
	for side in [-1.0, 1.0]:
		var sx: float = side
		_fan_piece(g, [[Vector3(.079*sx, .055, .03), .053, .073], [Vector3(.079*sx, .12, 0), .061, .063], [Vector3(.079*sx, .26, 0), .066, .07], [Vector3(.079*sx, .42, 0), .077, .080]], 0.75)
		_fan_piece(g, [[Vector3(.079*sx, .015, .06), .063, .109], [Vector3(.079*sx, .072, .04), .060, .095]], 1.0)
		_fan_piece(g, [[Vector3(.21*sx, .47, .035), .039, .04], [Vector3(.20*sx, .58, .015), .052, .049], [Vector3(.17*sx, .72, 0), .069, .061]], 1.25)
		_fan_piece(g, [[Vector3(.23*sx, .39, .07), .039, .036], [Vector3(.225*sx, .47, .035), .046, .046]], 1.50)
	return g.st.commit()

static func _fan_multimesh(root: Node3D, mesh: Mesh, material: Material, data: PackedFloat32Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = data.size() / 20
	mm.buffer = data
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

static func _crowd(root: Node3D, q: int, rows_info: Array, out: Dictionary, home_a: Color, home_b: Color, away_a: Color, away_b: Color) -> void:
	var density: float = [0.46, 0.74, 0.93][q]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var nl := _loop_n()
	# 3.3: gündelik giysiler (koyu mont, kot, gri, bej, beyaz) ağırlıklı; takım rengi oranı daha az
	# 3.36: tribün yayında açık renk kaynar: beyaz ve açık griler çoğunlukta, arada koyu montlar
	var palette := [Color(0.95, 0.95, 0.94), Color(0.88, 0.89, 0.92), Color(0.97, 0.96, 0.93), Color(0.1, 0.1, 0.12), Color(0.72, 0.75, 0.82), Color(0.2, 0.28, 0.46),
		Color(0.6, 0.18, 0.18), Color(0.9, 0.86, 0.76), Color(0.13, 0.15, 0.24), Color(0.5, 0.52, 0.56)]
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
					col = home_a.lightened(0.14) if r < 0.32 else (home_b if r < 0.46 else palette[rng.randi() % palette.size()])
				col = col * rng.randf_range(0.78, 1.0)
				var o := Vector3(pos.x, y - 0.06, pos.y)
				buf.append_array([x.x, 0.0, z.x, o.x, x.y, 1.0, z.y, o.y, x.z, 0.0, z.z, o.z,
					col.r, col.g, col.b, 1.0, rng.randf(), rng.randf(), rng.randf(), 1.0 if away else 0.0])
				n += 1
	# saha görevlileri: pano ile tribün arasındaki yürüyüş yolunda turuncu yelekliler, foto muhabirleri, koyu giysililer
	var gor := PackedFloat32Array()
	var yelek := [Color(1.0, 0.5, 0.2), Color(1.0, 0.5, 0.2), Color(0.12, 0.13, 0.2), Color(0.2, 0.4, 0.85), Color(0.95, 0.85, 0.15), Color(0.12, 0.13, 0.2)]
	var yp := _loop(-1.5)
	for j in yp.size() - 1:
		var L2 := yp[j].distance_to(yp[j + 1])
		var ad := int(L2 / 2.6)
		for i in ad:
			var q2 := yp[j].lerp(yp[j + 1], (i + rng.randf()) / ad)
			if q2.y > HZ - 2.0 or rng.randf() < 0.18:
				continue
			var nr := nl[j].lerp(nl[j + 1], 0.5).normalized()
			q2 += nr * rng.randf_range(-0.68, 0.68)
			# Korner kamerasında tek katlı kartların profillerini objektifin önüne getirme.
			if absf(q2.x) > HX - 4.0 and absf(q2.y) > HZ - 5.0: continue
			var yc: Color = yelek[rng.randi() % yelek.size()]
			gor.append_array([-nr.y, 0.0, -nr.x, q2.x, 0.0, 1.35, 0.0, 0.0, nr.x, 0.0, -nr.y, q2.y, yc.r, yc.g, yc.b, 1.0, rng.randf(), rng.randf() * 0.9, 0.0, 0.0])
	# yedek kulübesindeki oyuncular da kart olarak (takım renginde)
	var yk := PackedFloat32Array()
	for side in 2:
		var cx := -10.0 if side == 0 else 10.0
		for k in 7:
			var col2: Color = home_a if side == 0 else away_a
			yk.append_array([-1.0, 0.0, 0.0, cx - 2.7 + k * 0.9, 0.0, 1.0, 0.0, 0.12, 0.0, 0.0, -1.0, HZ + 3.25,
				col2.r, col2.g, col2.b, 1.0, rng.randf(), rng.randf(), 0.0, float(side)])
	# 3.36: ekranın alt kenarında, yakın taç çizgisinin dışındakiler: teknik direktörler, ısınan yedekler, foto muhabirleri (sırtları kameraya)
	var kn := PackedFloat32Array()
	for v in [[-13.0, 1.6, 0], [-9.0, 2.6, 2], [-5.5, 2.9, 2], [6.5, 2.7, 2], [9.5, 2.9, 2], [13.0, 1.5, 0], [0.8, 1.3, 3], [-30.0, 2.4, 4], [-26.5, 2.7, 4], [-23.0, 2.3, 4], [27.0, 2.4, 5], [30.0, 2.8, 5], [33.5, 2.3, 5], [-43.0, 2.6, 1], [44.0, 2.6, 1], [19.0, 3.0, 1], [-18.0, 3.0, 1]]:
		var kc: Color = [Color(0.1, 0.11, 0.16), Color(1.0, 0.5, 0.2), Color(0.16, 0.18, 0.28), Color(0.1, 0.75, 0.7), home_a.lightened(0.2), away_a.lightened(0.2)][v[2]]
		kn.append_array([1.6, 0.0, 0.0, v[0], 0.0, 1.55, 0.0, 0.0, 0.0, 0.0, 1.0, HZ + v[1], kc.r, kc.g, kc.b, 1.0, 1.0, rng.randf() * 0.9, 2.0, 0.0])
	# 3.33: karışık sıra: akıcılık için seyirci azaltılınca (ilk n kart çizilir) boşluklar tribüne dağılır
	# 3.34: yakın tribünün seyircisi ayrı ağda (oyun kamerasında hiç işlenmez)
	var uz := []
	var yn := []
	for i in n:
		(yn if buf[i * 20 + 11] > HZ + 4.0 else uz).append(i)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/crowd.gdshader")
	cm.set_shader_parameter("atlas", load("res://assets/saha/seyirci.png"))
	cm.set_shader_parameter("light_k", koyult([0.98, 0.86, 0.81][tod()]))
	var mms := []
	# 3D pitch-side crew and a small deterministic sample of the bottom rows at MED/HIGH.
	# Every other seat keeps the existing animated atlas; no high-poly spectator scene per person.
	var solid_mesh := _fan_volume()
	var solid_mat := ShaderMaterial.new()
	solid_mat.shader = load("res://shaders/crowd_volume.gdshader")
	solid_mat.set_shader_parameter("light_k", koyult([0.98, 0.86, 0.81][tod()]))
	var solid_count := 0
	for k in 2:
		var sira: Array = uz if k == 0 else yn
		for i in range(sira.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t: int = sira[i]
			sira[i] = sira[j]
			sira[j] = t
		var kar := PackedFloat32Array()
		var volumetric := PackedFloat32Array()
		var crew := gor if k == 0 else yk
		# LOW keeps the original distant cards. MED/HIGH substitute only a spaced sample of
		# the distant camera-side crew, plus the bench, for bounded triangle cost.
		var stride := [9999, 4, 3][q] as int
		for ci in crew.size() / 20:
			if q > 0 and (k == 1 or ci % stride == 0):
				volumetric.append_array(crew.slice(ci * 20, ci * 20 + 20))
			else:
				kar.append_array(crew.slice(ci * 20, ci * 20 + 20))
		var limit := [0, 20, 40][q] as int
		var picked := 0
		for i in sira:
			var row_y: float = buf[i * 20 + 7]
			if picked < limit and row_y < 3.3:
				volumetric.append_array(buf.slice(i * 20, i * 20 + 20))
				picked += 1
			else:
				kar.append_array(buf.slice(i * 20, i * 20 + 20))
		if not volumetric.is_empty():
			var solid := _fan_multimesh(root, solid_mesh, solid_mat, volumetric)
			mms.append(solid.multimesh)
			solid_count += solid.multimesh.instance_count
			if k == 1:
				out.yakin.append(solid)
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
	# Camera-side coaches have real silhouettes even at LOW; use existing technical area positions.
	var kmi := _fan_multimesh(root, solid_mesh, solid_mat, kn)
	kmi.visible = false
	solid_count += kmi.multimesh.instance_count
	mms.append(kmi.multimesh)
	var ta := Geo.new()          # teknik alan kesik çizgileri
	for sx in [-1.0, 1.0]:
		for i in 8:
			var x0: float = sx * (6.0 + i * 1.3)
			ta.quad(Vector3(x0, 0.012, HZ + 1.0), Vector3(x0 + 0.7, 0.012, HZ + 1.0), Vector3(x0 + 0.7, 0.012, HZ + 1.12), Vector3(x0, 0.012, HZ + 1.12), Vector3.UP)
	var tm := _m(Color(0.95, 0.95, 0.92))
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ta.instance(root, tm)
	out["yayin"] = [kmi]
	out["crowd"] = cm
	out["crowd_volume"] = solid_mat
	out["crowd_volume_count"] = solid_count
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
	m.set_shader_parameter("parlak", 0.78 if tod() == 2 else 0.91)
	m.set_shader_parameter("atlas", load("res://assets/saha/pano.png"))
	m.set_shader_parameter("sira", sira)
	m.set_shader_parameter("sonra", sira)
	m.set_shader_parameter("akis", akis)
	return m

static func _boards(root: Node3D, out: Dictionary) -> void:
	# 3.36: sahayı çepeçevre dönen, köşeleri yuvarlak tek LED pano (yakın kenar oyunda gizli)
	var on := _pano_mat(0.0)
	var arka := _m(Color(0.06, 0.065, 0.08), 0.8)
	const PH := 1.0
	var p := _loop(PANO_D)
	var n := _loop_n()
	var g := [Geo.new(), Geo.new()]
	var k := [Geo.new(), Geo.new()]
	var s := 0.0
	for j in range(p.size() - 2, -1, -1):          # ters yönde: yazı sahadan soldan sağa okunur
		var a := p[j + 1]
		var b := p[j]
		var L := a.distance_to(b)
		if L < 0.001:
			continue
		var i := 1 if (a.y + b.y) * 0.5 > HZ - 1.0 else 0
		var na := n[j + 1]
		var nb := n[j]
		var nn := -(na + nb).normalized()
		(g[i] as Geo).quad(_v3(a, 0.02), _v3(b, 0.02), _v3(b + nb * 0.1, PH), _v3(a + na * 0.1, PH), Vector3(nn.x, 0.1, nn.y).normalized(), -s / 16.0, -(s + L) / 16.0, 1.0, 0.0)
		(k[i] as Geo).quad(_v3(a + na * 0.1, PH), _v3(b + nb * 0.1, PH), _v3(b + nb * 0.45, 0.0), _v3(a + na * 0.45, 0.0), Vector3(-nn.x, 0.4, -nn.y).normalized())
		s += L
	for i in 2:
		var x := (g[i] as Geo).instance(root, on)
		var y := (k[i] as Geo).instance(root, arka)
		out["pano_arka%d" % i] = y
		if i == 1:
			out.yakin.append(x)
			out.yakin.append(y)
	# kale yanlarında çimde yatan reklam halıları (yayın kamerasından düz okunur)
	for r in 2:
		var hg := Geo.new()
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var zc: float = sz * (10.6 if r == 0 else 15.2)
				var xa: float = sx * (HX + 0.9)
				var xb: float = sx * (HX + 2.0)
				var w := 2.15
				# sağ kalede yazı uzaktan yakına, solda yakından uzağa akar
				hg.quad(Vector3(xa, 0.02, zc - sx * w), Vector3(xa, 0.02, zc + sx * w), Vector3(xb, 0.09, zc + sx * w), Vector3(xb, 0.09, zc - sx * w), Vector3.UP, 0.0, 0.25, 1.0, 0.0)
		var hm := _pano_mat(4.0 if r == 0 else 1.0)
		hm.render_priority = 1
		hg.instance(root, hm)
	out["boards"] = [on]
	out["pano"] = on

## Yayın kamerası ana tribünün önünde durur: yakın kenarın panoları, yedek kulübesi ve seyircisi oyunda çizilmez
static func yakin_goster(st: Dictionary, on: bool) -> void:
	for n in st.yakin:
		(n as Node3D).visible = on
	for n in st.yayin:
		(n as Node3D).visible = not on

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
