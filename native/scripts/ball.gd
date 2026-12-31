class_name Ball
extends Node3D
## Özel top fiziği: yerçekimi, hava direnci, Magnus (falso), sekme ve yuvarlanma.

const R := 0.14
const G := 9.81

static var wet := false
var vel := Vector3.ZERO
var spin := Vector3.ZERO
var mesh: MeshInstance3D
var shadow: MeshInstance3D
# 3.33: top yerde yuvarlanır, kendiliğinden zıplamaz (sahip: "top yere değmiyor, yere değsin, seksin"). hop yalnız havadan gelen
# topu ayağa/göğse indirirken kullanılır: mantıksal konum yerdeyken görüntü kontrol yüksekliğinden düşüp sönerek seker.
var hop := 0.0
var hop_v := 0.0
var _son := Vector3.INF
# 3.35 top akışı (sahip: "Topun akışı hiç gerçekçi değil"): oyun kuralları topu bir karede yer değiştirebilir (kontrol, kapma, vuruş
# noktası). Göz bunu görmez: goz = görünen yer - mantıksal yer; fark yumuşakça söner. Vuruşta top, ayak değene dek (tut) ayakta bekler.
var goz := Vector3.ZERO
var goz_k := 8.0
var tut := 0.0
var tut_v := Vector3.ZERO
var _son_m := Vector3.INF
var _ofs := Vector3.ZERO
var _ofs_once := Vector3.ZERO
var _vs := 0.79
var _alt := 0.0
# 3.31 gerçek dönüş: top artık her an hızına göre yuvarlanıyormuş gibi dönmez. Vuruşta aldığı dönüşle havada döner, yere değince
# önce kayar, sonra yuvarlanmaya geçer. om: açısal hız (rad/s, dünya ekseni)
var om := Vector3.ZERO
var bounced := 0.0                # bu adımda yere çarpma hızı (Match ses çalar ve sıfırlar)
var trail: MeshInstance3D
var trail_mat: ShaderMaterial
var smat: ShaderMaterial
var _tr_v := Vector3.ZERO

func _ready() -> void:
	mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	mesh.mesh = sm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
// Beyaz maç topu (3.34, özgün): 12 koyu benek ikosahedron köşelerinde, çevrelerinde ince turkuaz halka; uzaktan da topun döndüğü okunur.
uniform float wet = 0.0;
varying vec3 n;
void vertex(){ n = VERTEX; }
void fragment(){
	vec3 p = normalize(n);
	vec3 a = abs(p);
	// en yakın ikosahedron köşesinin kosinüsü (0, ±1, ±φ ve döngüleri)
	float m = max(max(a.y * 0.5257 + a.z * 0.8507, a.z * 0.5257 + a.x * 0.8507), a.x * 0.5257 + a.y * 0.8507);
	float fw = fwidth(m) + 0.002;
	float b = smoothstep(0.945 - fw, 0.945 + fw, m);
	float h = smoothstep(0.915 - fw, 0.915 + fw, m) - b;
	// İnce panel ekleri yakında belirgin, yayın mesafesinde top beyaz kalır.
	float far_ball = smoothstep(0.012, 0.1, fwidth(m));
	float seam = (1.0 - smoothstep(0.001, 0.004 + fw, abs(m - 0.904))) * (1.0 - far_ball);
	vec3 col = mix(vec3(0.96, 0.965, 0.965), vec3(0.03, 0.052, 0.11), b * (1.0 - far_ball * 0.52));
	col *= 1.0 - seam * 0.26;
	col = mix(col, vec3(0.1, 0.5, 0.62), h * 0.55);
	ALBEDO = col;
	EMISSION = col * far_ball * 0.34;
	ROUGHNESS = mix(0.38, 0.12, wet);
	SPECULAR = mix(0.55, 0.8, wet);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("wet", 1.0 if wet else 0.0)
	mesh.material_override = mat
	mesh.scale = Vector3.ONE * 0.79
	add_child(mesh)
	# Gölge: ayak dibinde sıkı temas gölgesi + ışık yönlerinde uzaklaşan gölgeler (gece dört projektör, gündüz güneş).
	# Top yerdeyken hepsi topun altında birleşir, havalanınca ayrılır: yüksekliği göz buradan okur.
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	shadow.mesh = pm
	var ssh := Shader.new()
	ssh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 o1 = vec4(0.0);
uniform vec4 o2 = vec4(0.0);
uniform float r = 0.13;
uniform float yumusak = 0.06;
uniform float alt_k = 0.6;
uniform float yan_k = 0.2;
varying vec2 p;
void vertex(){ p = (mat3(MODEL_MATRIX) * VERTEX).xz; }
float g(vec2 c){ return 1.0 - smoothstep(max(r - yumusak, 0.0), r + yumusak, length(p - c)); }
void fragment(){
	float d = length(p) / r;
	float a = (1.0 - smoothstep(0.15, 1.25, d)) * alt_k;
	a = 1.0 - (1.0 - a) * (1.0 - g(o1.xy) * yan_k) * (1.0 - g(o1.zw) * yan_k) * (1.0 - g(o2.xy) * yan_k) * (1.0 - g(o2.zw) * yan_k);
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
"""
	smat = ShaderMaterial.new()
	smat.shader = ssh
	shadow.material_override = smat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.top_level = true
	add_child(shadow)
	# Hızlı şut/pasta hareket bulanıklığı: topun arkasında kısa, saydam iz (tek dörtgen; köşeleri gölgelendirici yerleştirir)
	trail = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	trail.mesh = qm
	trail.top_level = true
	trail.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail_mat = ShaderMaterial.new()
	trail_mat.shader = load("res://shaders/ball_trail.gdshader")
	trail.material_override = trail_mat
	trail.visible = false
	add_child(trail)

func on_ground() -> bool:
	return position.y <= R + 0.02 and absf(vel.y) < 0.8

func step(delta: float) -> void:
	var speed := vel.length()
	var acc := Vector3(0, -G, 0)
	if speed > 0.01:
		acc -= vel * (0.0105 * speed)           # hava direnci
		acc += spin.cross(vel) * 0.0105         # Magnus
	vel += acc * delta
	position += vel * delta
	spin *= maxf(0.0, 1.0 - 0.45 * delta)
	_kenar()
	if position.y < R:
		position.y = R
		if vel.y < -SEK_ESIK:
			bounced = -vel.y
			vel = sek(vel)
			spin *= 0.6
		else:
			vel.y = 0.0
	if on_ground():
		var flat := Vector3(vel.x, 0, vel.z)
		var f := flat.length()
		if f > 0.0:
			var nf := maxf(0.0, f - surt(f) * delta)
			vel.x *= nf / f
			vel.z *= nf / f
	roll_visual(delta)

## 3.36: saha dışına çıkan top panoya çarpıp geri seker, üstünden aşarsa tribünde kalır (eskiden panonun ve seyircinin
## içinden geçip stadın dışına kadar yuvarlanıyordu)
const PANO := Vector2(57.15, 38.15)
func _kenar() -> void:
	for i in [0, 2]:
		var s: float = PANO.x if i == 0 else PANO.y
		var a := absf(position[i])
		if a <= s:
			continue
		var y := signf(position[i])
		if a < s + 0.9 and position.y < 1.1:
			position[i] = y * s
			if vel[i] * y > 0.0:
				vel[i] *= -0.32
				vel[2 - i] *= 0.7
				vel.y *= 0.6
				spin *= 0.3
		elif a > s + 7.0:
			position[i] = y * (s + 7.0)
			vel *= 0.2

## Yerde yavaşlama (m/s²): sert vuruşta çimde kayar, çabuk yavaşlar; yuvarlanmaya geçince uzun ve yumuşak söner
## (3.35; eskiden sabite yakındı, yavaş top birden duruyordu). Pas planı da bunu kullanır (Match._roll_decel).
static func surt(f: float) -> float:
	var roll := smoothstep(0.15, 2.0, f)
	return (lerpf(0.43, 0.75, roll) + f * 0.14) if wet else (lerpf(0.64, 1.1, roll) + f * 0.18)

const SEK_ESIK := 0.55
## Yere çarpma: yükseklik her sekmede azalır, sert çarpışta yatay hız daha çok düşer; ıslak çimde az seker, daha çok kayar.
static func sek(v: Vector3) -> Vector3:
	var u := clampf(-v.y / 7.0, 0.0, 1.0)
	var e := lerpf(0.6, 0.5, u) * (0.8 if wet else 1.0)
	var k := 1.0 - lerpf(0.03, 0.15, u) * (0.5 if wet else 1.0)
	return Vector3(v.x * k, -v.y * e, v.z * k)

## Havadan gelen top kontrol edildi: h (m) yükseklikten yere iner
func indir(h: float, v: float) -> void:
	hop = clampf(h, 0.0, 2.2)
	hop_v = clampf(v, -4.0, 0.6)
	_ofs = goz + Vector3(0, hop, 0)         # mantıksal yer bu karede yere iner, görüntü havada kalır

func roll_visual(delta: float) -> void:
	if hop > 0.0:
		hop_v -= G * delta
		hop += hop_v * delta
		if hop <= 0.0:
			hop = 0.0
			if hop_v < -SEK_ESIK:
				bounced = maxf(bounced, -hop_v)
				hop_v = -hop_v * 0.36
				hop = 0.0005
			else:
				hop_v = 0.0
		if position.y > R + 0.25:
			hop = 0.0
			hop_v = 0.0
	_goz_adim(delta)
	# Yayın kamerasında top uzakta biraz büyük çizilir (en çok %14; eskiden %45'ti ve oyuncunun yanında havada duruyor gibiydi).
	# Yalnız görüntü; altı hep yere değer.
	var vs := 0.79
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		vs = clampf(0.79 + (cam.global_position.distance_to(global_position) - 11.0) * 0.007, 0.79, 0.9)
	_vs = vs
	var gor := maxf(position.y - R + hop + goz.y, 0.0)           # topun altının yerden yüksekliği
	_alt = gor
	var ground := gor <= 0.03
	mesh.scale = Vector3.ONE * vs
	# dönüş: gerçekten kat ettiği yoldan (yerde kaymadan yuvarlanır; ilk anda kısa süre kayar), havada vuruştaki dönüş korunur
	var gp := position + goz
	var yol := gp - _son if _son != Vector3.INF else Vector3.ZERO
	_son = gp
	var fl := Vector3(yol.x, 0, yol.z) / maxf(delta, 0.0005)
	if fl.length() > 45.0:
		fl = Vector3.ZERO
	var roll := Vector3.UP.cross(fl) / (R * 0.79) if fl.length() > 0.05 else Vector3.ZERO
	if ground:
		om = om.lerp(roll, 1.0 - exp(-(7.0 if wet else 13.0) * delta))
	else:
		om *= 1.0 - 0.25 * delta
	var w := om.length()
	if w > 0.05:
		# 60 karede tam turu geçen dönüş göz yanılmasıyla ters döner gibi görünür: görünen hız sınırlı
		mesh.quaternion = (Quaternion(om / w, minf(w, 34.0) * delta) * mesh.quaternion).normalized()
	_golge(gor, vs)
	_tr_v = _tr_v.lerp(vel, 1.0 - exp(-22.0 * delta))
	var sp := _tr_v.length()
	# 3.35: iz yalnız sert şutta ve ince; eskiden her pasta topun arkasında beyaz çizgi kalıyordu
	var tr := clampf((sp - 19.0) / 14.0, 0.0, 1.0)
	trail.visible = tr > 0.02 and tut <= 0.0
	if trail.visible:
		trail_mat.set_shader_parameter("tail", -_tr_v * lerpf(0.016, 0.034, tr))
		trail_mat.set_shader_parameter("rad", R * vs * 0.85)
		trail_mat.set_shader_parameter("alpha", tr * 0.3)
	_ofs_once = _ofs
	_ofs = goz + Vector3(0, hop, 0)
	goster(1.0)

const GOZ_EN := 3.2                        # bundan büyük yer değiştirme (duran top) hemen görünür
func _goz_adim(delta: float) -> void:
	if _son_m == Vector3.INF:
		_son_m = position
		goz = Vector3.ZERO
		return
	var ham := position - _son_m
	_son_m = position
	if tut > 0.0:
		tut -= delta
		goz_k = 5.0
		goz -= Vector3(ham.x, 0, ham.z) - tut_v * delta
		if position.y < R + 0.6:
			goz.y -= maxf(ham.y, 0.0)
	else:
		var fark := Vector3(ham.x - vel.x * delta, 0, ham.z - vel.z * delta)
		if fark.length() > 0.045:
			goz -= fark
		var fy := ham.y - vel.y * delta
		if absf(fy) > 0.2 and hop <= 0.0:
			goz.y -= fy
		goz *= exp(-goz_k * delta)
		goz_k = move_toward(goz_k, 8.0, 10.0 * delta)
		if goz.length_squared() < 0.00001:
			goz = Vector3.ZERO
	if Vector2(goz.x, goz.z).length() > GOZ_EN:
		goz = Vector3.ZERO
		tut = 0.0

## Kare arası çizim (Match._interp_apply): f 0..1 son iki fizik adımı arası
func goster(f: float) -> void:
	var o := _ofs_once.lerp(_ofs, f)
	mesh.position = o + Vector3(0, R * (_vs - 1.0), 0)
	shadow.global_position = Vector3(global_position.x + o.x, 0.02, global_position.z + o.z)
	if trail.visible:
		trail.global_position = global_position + mesh.position

## Ekranda görünen yer
func gorunen() -> Vector3:
	return position + goz + Vector3(0, hop, 0)

## Tekrar: kayıttaki yer zaten görünen yerdir
func sifirla_yer() -> void:
	goz = Vector3.ZERO
	tut = 0.0
	hop = 0.0
	_son_m = Vector3.INF

## Duran top: yer değişimi hemen görünür
func sifirla() -> void:
	goz = Vector3.ZERO
	tut = 0.0
	hop = 0.0
	hop_v = 0.0
	_son_m = position
	_son = position
	_ofs = Vector3.ZERO
	_ofs_once = Vector3.ZERO
	if is_inside_tree():
		goster(1.0)

static var gunes := Vector2.ZERO           # gündüz: yerdeki gölge kayması / yükseklik (Match kurar)
func _golge(h: float, vs: float) -> void:
	var rr := R * vs
	var kay := minf(h, 5.0)
	var gece := false      # 3.34: tek ana ışık
	if gece:
		var a := Vector2(0.85, 0.53) * kay * 0.95
		smat.set_shader_parameter("o1", Vector4(a.x, a.y, -a.x, a.y))
		smat.set_shader_parameter("o2", Vector4(a.x, -a.y, -a.x, -a.y))
	else:
		var a := gunes * kay
		smat.set_shader_parameter("o1", Vector4(a.x, a.y, a.x, a.y))
		smat.set_shader_parameter("o2", Vector4(a.x, a.y, a.x, a.y))
	smat.set_shader_parameter("r", rr)
	smat.set_shader_parameter("yumusak", 0.05 + h * 0.05)
	smat.set_shader_parameter("alt_k", 0.62 * clampf(1.0 - h * 0.9, 0.22, 1.0))
	smat.set_shader_parameter("yan_k", (0.2 if gece else 0.17) * clampf(1.0 - h * 0.14, 0.25, 1.0))
	var boy := 2.0 * (rr * 1.3 + 0.06 + h * 0.05 + (kay * 1.0 if gece else gunes.length() * kay))
	shadow.scale = Vector3(boy, 1.0, boy)

## Vuruşta top dönüş alır: falso (spin) + yerden vuruşta hafif geri, aşırtmada belirgin geri dönüş.
func struck(v: Vector3, sp: Vector3) -> void:
	var side := Vector3.UP.cross(Vector3(v.x, 0, v.z).normalized())
	om = sp * 1.6 - side * (4.0 + clampf(v.y, 0.0, 12.0) * 1.6)

## t saniye sonraki konumu kabaca tahmin eder (uçuş + yuvarlanma).
func predict(t: float) -> Vector3:
	var path := predict_path(t, 0.05)
	return path[path.size() - 1]

## 0, dt, 2dt … t anlarındaki tahmini konumlar (Ball.step ile aynı model).
func predict_path(t: float, dt: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var p := position
	var v := vel
	var sp := spin
	var n := int(t / dt)
	out.append(p)
	for i in n:
		var s := v.length()
		v += (Vector3(0, -G, 0) - v * (0.0105 * s) + sp.cross(v) * 0.0105) * dt
		sp *= 1.0 - 0.45 * dt
		p += v * dt
		if p.y < R:
			p.y = R
			if v.y < -SEK_ESIK:
				v = sek(v)
				sp *= 0.6
			else:
				v.y = 0.0
		if p.y <= R + 0.02 and absf(v.y) < 0.8:
			var fl := Vector2(v.x, v.z).length()
			if fl > 0.0:
				var nf := maxf(0.0, fl - surt(fl) * dt)
				v.x *= nf / fl
				v.z *= nf / fl
		out.append(p)
	return out
