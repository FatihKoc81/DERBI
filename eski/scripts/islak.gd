class_name Islak
extends MultiMeshInstance3D
## 3.33 (sahip 2026-12-24: "Yer ıslaksa yerden su sıçrasın"): yağmurlu maçta top, ayak ve kayma sıçraması. Damlalar halka tampondadır;
## doğuşta bir kez yazılır, uçuşu gölgelendirici hesaplar: tek çizim, kare başına işlemci yükü yok. En düşük kalitede hiç kurulmaz.

var t := 0.0
var toplam := 0                # denemeler için: çıkan damla sayısı
var _i := 0
var _n := 0
var _mat: ShaderMaterial
var _r := RandomNumberGenerator.new()

func kur(q: int) -> void:
	_n = 320 if q >= 2 else 180
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = qm
	mm.instance_count = _n
	for i in _n:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_color(i, Color(0, 0, 0))
		mm.set_instance_custom_data(i, Color(-99, 0.1, 0, 0))
	multimesh = mm
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/islak.gdshader")
	_mat.set_shader_parameter("renk", [Color(0.9, 0.93, 0.96), Color(0.92, 0.85, 0.8), Color(0.74, 0.8, 0.88)][Stadium.tod()])
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-70, -2, -50), Vector3(140, 12, 100))

func ilerle(d: float) -> void:
	t += d
	_mat.set_shader_parameter("simdi", t)

func _ekle(p: Vector3, v: Vector3, omur: float, boy: float, tur: float) -> void:
	multimesh.set_instance_transform(_i, Transform3D(Basis(), p))
	multimesh.set_instance_color(_i, Color(v.x, v.y, v.z))
	multimesh.set_instance_custom_data(_i, Color(t, omur, boy, tur))
	_i = (_i + 1) % _n
	toplam += 1

## n damla: v yönünde, dağınık. guc: yukarı fırlama hızı (m/s)
func sic(p: Vector3, v: Vector3, n: int, guc: float, bugu := true) -> void:
	var o := Vector3(p.x, 0.03, p.z)
	for k in n:
		var a := _r.randf() * TAU
		var g := _r.randf_range(0.25, 0.75) * guc
		_ekle(o + Vector3(cos(a), 0, sin(a)) * 0.07, v * _r.randf_range(0.35, 0.95) + Vector3(cos(a) * g, _r.randf_range(0.45, 1.0) * guc, sin(a) * g),
			_r.randf_range(0.3, 0.62), _r.randf_range(0.011, 0.024), 0.0)
	if bugu:
		_ekle(o + Vector3(0, 0.08, 0), v * 0.4 + Vector3(0, guc * 0.25, 0), 0.4, 0.22 + guc * 0.07, 2.0)

func halka(p: Vector3, boy: float) -> void:
	_ekle(Vector3(p.x, 0.02, p.z), Vector3.ZERO, 0.45, boy, 1.0)

func iz(p: Vector3, v: Vector3, boy: float, omur: float) -> void:
	_ekle(Vector3(p.x, 0.016, p.z), v, omur, boy, 3.0)
