class_name Ball
extends Node3D
## Özel top fiziği: yerçekimi, hava direnci, Magnus (falso), sekme ve yuvarlanma.

const R := 0.14
const G := 9.81

var vel := Vector3.ZERO
var spin := Vector3.ZERO
var mesh: MeshInstance3D
var shadow: MeshInstance3D

func _ready() -> void:
	mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	mesh.mesh = sm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 n;
void vertex(){ n = VERTEX; }
void fragment(){
	vec3 p = normalize(n);
	float a = (abs(p.x) > 0.93 || abs(p.y) > 0.93 || abs(p.z) > 0.93) ? 1.0 : 0.0;
	float seam = step(0.97, abs(sin(atan(p.z, p.x) * 3.0))) * 0.4;
	vec3 base = mix(vec3(0.96), vec3(0.06, 0.12, 0.45), a);
	ALBEDO = base * (1.0 - seam);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mesh.material_override = mat
	add_child(mesh)
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.42, 0.42)
	shadow.mesh = pm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0, 0, 0, 0.45)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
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
			vel.y = -vel.y * 0.52
			vel.x *= 0.86
			vel.z *= 0.86
			spin *= 0.6
		else:
			vel.y = 0.0
	if on_ground():
		var flat := Vector3(vel.x, 0, vel.z)
		var f := flat.length()
		if f > 0.0:
			var nf := maxf(0.0, f - (2.4 + f * 0.06) * delta)
			vel.x *= nf / f
			vel.z *= nf / f
	roll_visual(delta)

func roll_visual(delta: float) -> void:
	var flat := Vector3(vel.x, 0, vel.z)
	if flat.length() > 0.05:
		var axis := Vector3.UP.cross(flat.normalized())
		mesh.rotate(axis, flat.length() / R * delta)
	shadow.global_position = Vector3(global_position.x, 0.025, global_position.z)
	var h := clampf(1.0 - position.y * 0.08, 0.35, 1.0)
	shadow.scale = Vector3.ONE * (1.6 - h * 0.6)

## t saniye sonraki konumu kabaca tahmin eder (uçuş + yuvarlanma).
func predict(t: float) -> Vector3:
	var p := position
	var v := vel
	var sp := spin
	var dt := 0.05
	var n := int(t / dt)
	for i in n:
		var s := v.length()
		v += (Vector3(0, -G, 0) - v * (0.0105 * s) + sp.cross(v) * 0.0105) * dt
		sp *= 1.0 - 0.45 * dt
		p += v * dt
		if p.y < R:
			p.y = R
			v.y = absf(v.y) * 0.5 if v.y < -1.2 else 0.0
			var fl := Vector2(v.x, v.z).length()
			if fl > 0.0:
				var nf := maxf(0.0, fl - (2.4 + fl * 0.06) * dt)
				v.x *= nf / fl
				v.z *= nf / fl
	return p
