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
# 3.25: top sürmede görsel sekme (yalnız ağ kayar; mantıksal konum yerde kalır)
var hop := 0.0
var hop_v := 0.0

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
	add_child(mesh)
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.5, 0.5)
	shadow.mesh = pm
	var ssh := Shader.new()
	ssh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.55;
void fragment(){
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = (1.0 - smoothstep(0.2, 1.0, d)) * strength;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = ssh
	shadow.material_override = smat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.top_level = true
	add_child(shadow)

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
		if vel.y < -1.2:
			vel.y = -vel.y * (0.42 if wet else 0.52)
			vel.x *= 0.93 if wet else 0.86
			vel.z *= 0.93 if wet else 0.86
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

## Top sürmede dokunuşta top yerden hafifçe sekip yuvarlanır (görsel).
func bounce(v: float) -> void:
	hop_v = maxf(hop_v, v)

func roll_visual(delta: float) -> void:
	if hop > 0.0 or hop_v > 0.0:
		hop_v -= G * delta
		hop += hop_v * delta
		if hop <= 0.0:
			hop = 0.0
			hop_v = -hop_v * 0.38 if hop_v < -0.45 else 0.0
		if position.y > R + 0.05:
			hop = 0.0
			hop_v = 0.0
	# 3.30: yayın kamerasında top uzakta birkaç piksele iniyordu; uzaklıkla en çok 1.45 kat büyük çizilir
	# (yalnız görüntü; fizik yarıçapı aynı). Büyüyen top yere gömülmesin diye merkez yükselir.
	var vs := 1.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		vs = clampf(1.0 + (cam.global_position.distance_to(global_position) - 18.0) * 0.016, 1.0, 1.45)
	mesh.scale = Vector3.ONE * vs
	mesh.position.y = hop + R * (vs - 1.0)
	var flat := Vector3(vel.x, 0, vel.z)
	if flat.length() > 0.05:
		var axis := Vector3.UP.cross(flat.normalized())
		mesh.rotate(axis, flat.length() / R * delta)
	shadow.global_position = Vector3(global_position.x, 0.025, global_position.z)
	var h := clampf(1.0 - position.y * 0.08, 0.35, 1.0)
	shadow.scale = Vector3.ONE * (1.6 - h * 0.6)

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
			v.y = absf(v.y) * 0.5 if v.y < -1.2 else 0.0
		if p.y <= R + 0.02 and absf(v.y) < 0.8:
			var fl := Vector2(v.x, v.z).length()
			if fl > 0.0:
				var nf := maxf(0.0, fl - ((1.75 if wet else 2.4) + fl * 0.06) * dt)
				v.x *= nf / fl
				v.z *= nf / fl
		out.append(p)
	return out
