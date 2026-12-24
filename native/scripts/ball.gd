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
// Altı panelli maç topu (özgün tasarım): küp yüzü panelleri, ince dikiş, her panelde kavisli renkli kuşak.
uniform vec3 acc_a : source_color = vec3(0.05, 0.35, 0.95);
uniform vec3 acc_b : source_color = vec3(0.98, 0.42, 0.06);
uniform float wet = 0.0;
varying vec3 n;
void vertex(){ n = VERTEX; }
void fragment(){
	vec3 p = normalize(n);
	vec3 a = abs(p);
	float m = max(a.x, max(a.y, a.z));
	vec2 uv; float face; float sgn;
	if (m == a.x) { uv = p.yz / a.x; face = 0.0; sgn = sign(p.x); }
	else if (m == a.y) { uv = p.zx / a.y; face = 1.0; sgn = sign(p.y); }
	else { uv = p.xy / a.z; face = 2.0; sgn = sign(p.z); }
	// dikiş: iki büyük bileşen eşitlendiğinde panel kenarı
	vec3 s3 = vec3(a.x, a.y, a.z);
	float mid = a.x + a.y + a.z - m - min(a.x, min(a.y, a.z));
	float seam = 1.0 - smoothstep(0.0, 0.035, m - mid);
	float fw = fwidth(uv.x) + fwidth(uv.y);
	float band = abs(uv.y - 0.42 * sin(uv.x * 2.1 + face * 1.7 + sgn));
	float k = 1.0 - smoothstep(0.13, 0.13 + fw, band);
	float edge = (1.0 - smoothstep(0.17, 0.17 + fw, band)) - k;
	vec3 accent = mix(acc_a, acc_b, step(0.0, sgn) * 0.0 + mod(face + (sgn > 0.0 ? 1.0 : 0.0), 2.0));
	accent = mix(accent, accent * 0.55, smoothstep(-1.0, 1.0, uv.x) * 0.6);
	vec3 col = vec3(0.95, 0.95, 0.94);
	col = mix(col, accent, k);
	col = mix(col, vec3(0.08, 0.09, 0.12), edge * 0.85);
	col *= 1.0 - seam * 0.55;
	ALBEDO = col;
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
			var nf := maxf(0.0, f - ((1.75 if wet else 2.4) + f * 0.06) * delta)
			vel.x *= nf / f
			vel.z *= nf / f
	roll_visual(delta)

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
	# Yayın kamerasında top uzakta biraz büyük çizilir (en çok %14; eskiden %45'ti ve oyuncunun yanında havada duruyor gibiydi).
	# Yalnız görüntü; altı hep yere değer.
	var vs := 0.79
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		vs = clampf(0.79 + (cam.global_position.distance_to(global_position) - 11.0) * 0.007, 0.79, 0.9)
	var gor := position.y - R + hop           # topun altının yerden yüksekliği
	var ground := gor <= 0.03
	mesh.scale = Vector3.ONE * vs
	mesh.position.y = hop + R * (vs - 1.0)
	# dönüş: gerçekten kat ettiği yoldan (yerde kaymadan yuvarlanır; ilk anda kısa süre kayar), havada vuruştaki dönüş korunur
	var gp := position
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
	_golge(maxf(gor, 0.0), vs)
	_tr_v = _tr_v.lerp(vel, 1.0 - exp(-22.0 * delta))
	var sp := _tr_v.length()
	var tr := clampf((sp - 13.0) / 14.0, 0.0, 1.0)
	trail.visible = tr > 0.02
	if trail.visible:
		trail.global_position = global_position + Vector3(0, mesh.position.y, 0)
		trail_mat.set_shader_parameter("tail", -_tr_v * lerpf(0.03, 0.062, tr))
		trail_mat.set_shader_parameter("rad", R * vs * 0.92)
		trail_mat.set_shader_parameter("alpha", tr * 0.5)

static var gunes := Vector2.ZERO           # gündüz: yerdeki gölge kayması / yükseklik (Match kurar)
func _golge(h: float, vs: float) -> void:
	var rr := R * vs
	var kay := minf(h, 5.0)
	var gece := Stadium.tod() == 2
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
	shadow.global_position = Vector3(global_position.x, 0.02, global_position.z)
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
				var nf := maxf(0.0, fl - ((1.75 if wet else 2.4) + fl * 0.06) * dt)
				v.x *= nf / fl
				v.z *= nf / fl
		out.append(p)
	return out
