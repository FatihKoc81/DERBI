class_name PlayerModel
extends Node3D
## İskeletli prosedürel futbolcu: tek parça deri ağı (saç stili + ayrıntı düzeyine göre önbellekli ArrayMesh),
## forma/ten/saç şader parametreleri ve saf poz fonksiyonu (aynı girişle aynı duruş; tekrar oynatımı bunu kullanır).
## Model +Z yönüne bakar, sol tarafı +X'tir.

const B_ROOT := 0
const B_HIPS := 1
const B_SPINE := 2
const B_CHEST := 3
const B_NECK := 4
const B_HEAD := 5
const B_UARM_L := 6
const B_FARM_L := 7
const B_HAND_L := 8
const B_UARM_R := 9
const B_FARM_R := 10
const B_HAND_R := 11
const B_THIGH_L := 12
const B_SHIN_L := 13
const B_FOOT_L := 14
const B_THIGH_R := 15
const B_SHIN_R := 16
const B_FOOT_R := 17
const B_COUNT := 18

const BONE_NAMES := ["root", "hips", "spine", "chest", "neck", "head", "uarm_l", "farm_l", "hand_l", "uarm_r", "farm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const BONE_PARENT := [-1, 0, 1, 2, 3, 4, 3, 6, 7, 3, 9, 10, 1, 12, 13, 1, 15, 16]
const BONE_OFS := [
	Vector3(0, 0, 0), Vector3(0, 1.02, 0), Vector3(0, 0.11, 0), Vector3(0, 0.19, 0), Vector3(0, 0.23, 0), Vector3(0, 0.09, 0.01),
	Vector3(0.179, 0.13, -0.01), Vector3(0, -0.27, 0), Vector3(0, -0.26, 0),
	Vector3(-0.179, 0.13, -0.01), Vector3(0, -0.27, 0), Vector3(0, -0.26, 0),
	Vector3(0.095, -0.07, 0), Vector3(0, -0.43, 0), Vector3(0, -0.445, 0),
	Vector3(-0.095, -0.07, 0), Vector3(0, -0.43, 0), Vector3(0, -0.445, 0),
]
## 3.39 parmak kemikleri (tools/players/el.py ağırlıklarıyla): sol kök, orta, başparmak; sağ kök, orta, başparmak. Oyun pozlarının
## dışında tutulur (B_COUNT aynı): el_sik() yalnız yakın çekimde ve değiştiğinde yazar, oyun kamerasında maliyeti yok.
const EL_AD := ["parmak_l", "parmak2_l", "basp_l", "parmak_r", "parmak2_r", "basp_r"]
const EL_ANA := [B_HAND_L, 18, B_HAND_L, B_HAND_R, 21, B_HAND_R]
const EL_YER := [Vector3(0.1743, 0.8315, -0.0092), Vector3(0.1499, 0.7938, -0.0178), Vector3(0.1758, 0.8689, 0.0224)]
const EL_EKS := [Vector3(-0.388, -0.197, 0.900), Vector3(-0.350, -0.419, 0.838), Vector3(0.517, -0.423, 0.743)]
const L_THIGH := 0.43
const L_SHIN := 0.445
const LEG := 0.875

# Bölge kimlikleri (şaderdeki ile aynı)
const R_SKIN := 0
const R_SHIRT := 1
const R_TRIM := 2
const R_SHORTS := 3
const R_SOCKS := 4
const R_BAND := 5
const R_BOOTS := 6
const R_HAIR := 7
const R_HANDS := 8
const R_ARMS := 9
const R_FACE := 10
const R_SLEEVE := 12

const SKINS := [Color(0.84, 0.66, 0.55), Color(0.78, 0.59, 0.47), Color(0.70, 0.51, 0.38), Color(0.55, 0.38, 0.27), Color(0.41, 0.27, 0.185), Color(0.285, 0.19, 0.135)]
const HAIR_COLORS := [Color(0.05, 0.042, 0.036), Color(0.13, 0.085, 0.055), Color(0.24, 0.155, 0.09), Color(0.52, 0.39, 0.23), Color(0.235, 0.12, 0.062), Color(0.10, 0.07, 0.05)]
const HAIR_STYLES := 6          # 0 kısa, 1 kazıtılmış, 2 hacimli, 3 kıvırcık, 4 uzun, 5 kel

const J_BELDE := 1         # iki el belde
const J_KAVUSUK := 2      # kollar kavuşuk
const J_TEKEL := 3        # bir el belde, ağırlık bir bacakta
const J_DIZDE := 4        # eller dizde, soluklanma
const J_ARKADA := 5       # eller arkada
const J_ESNE := 6         # kolu göğsün önünden çekip omuz esnetme
const J_ARMA := 7         # el göğüsteki armada
const J_ISTE_R := 8       # topu istiyor: sağ kol havada
const J_ISTE_L := 9
const J_GOSTER_R := 10    # eliyle yer gösteriyor
const J_GOSTER_L := 11
const J_ALKIS := 12       # arkadaşını alkışlıyor
const J_TER := 13         # koluyla terini siliyor
const J_RAHAT := 14       # kollar serbest, ağırlık bir yanda
const J_FORMA := 15       # iki eliyle formasını çekip düzeltiyor

const ST_NONE := 0
const ST_JOCKEY := 1
const ST_GK := 2
const ST_HOLD := 3

static var _skin: Skin

var skel: Skeleton3D
var mesh_inst: MeshInstance3D
var hair_inst: MeshInstance3D
var variant := 0
var mat: ShaderMaterial              # uzak gövde
var mats: Array[ShaderMaterial] = [] # uzak, yakın, saç (ortak parametreler hepsine yazılır)
var near_inst: MeshInstance3D
## 3.34: yere yatırılmış net gölge (yalnız maçta; menüdeki vitrin oyuncularında kapalı)
var golge_inst: MeshInstance3D
## 3.36: yayın kamerası bütün takımı gösterir; o uzaklıkta üçte bir üçgenli gövde çizilir (tools: _lod_uret.gd)
var uzak_inst: MeshInstance3D
var uzak_mi := false
static var golge_ac := false
static var _golge_m: ShaderMaterial
static func golge_mat() -> ShaderMaterial:
	if _golge_m == null:
		_golge_m = ShaderMaterial.new()
		_golge_m.shader = load("res://shaders/oyuncu_golge.gdshader")
	return _golge_m
var face_inst: MeshInstance3D
var face_mat: ShaderMaterial
## 3.31 yüz ifadesi (yakın çekimde): x göz kırpma, y ağız açma, z gülümseme, w kaş çatma
var near_cam := false
var expr := Vector4.ZERO
var expr_tgt := Vector4.ZERO
var _blink_t := randf() * 3.0
var _flut := 0.0
var hair_style := 0
var hip_off := Vector3.ZERO
## 3.8 ayak kilidi: bacak başına yere basma ağırlığı (0..1), uçuşta tutulan kalça yüksekliği
var plant := [0.0, 0.0]
var plant_base := [0.0, 0.0]
var plant_on := false
var _r := PackedVector3Array()
var _rest_hips: Vector3 = BONE_OFS[B_HIPS]
const Mocap := preload("res://scripts/mocap.gd")
## 3.33: yakın/uzak gövde seçimi ekrandaki boya göre (Match._cull_poses); görünmeyen takım çizilmez, deri hesabı yapılmaz
var yakin_mi := false
var yakin_sac: Array[MeshInstance3D] = []
var uzak_sac: Array[MeshInstance3D] = []
var _isin := false
func yakin(on: bool, isin := false, uzak := false) -> void:
	if uzak_inst != null and uzak != uzak_mi:
		uzak_mi = uzak
		uzak_inst.visible = uzak and not yakin_mi
		mesh_inst.visible = not uzak and not yakin_mi
		for m in uzak_sac:
			m.visible = _sac_gor()
	if near_inst != null and isin != _isin:
		# açılışta kamera oyunculara bakmasa da ayrıntılı takım çizim sırasına girsin (gölgelendirici önceden derlenir)
		_isin = isin
		for m in [near_inst, face_inst] + yakin_sac:
			m.extra_cull_margin = 400.0 if isin else 0.0
	if on == yakin_mi or near_inst == null:
		return
	yakin_mi = on
	near_inst.visible = on
	face_inst.visible = on
	mesh_inst.visible = not on and not uzak_mi
	uzak_inst.visible = not on and uzak_mi
	for m in yakin_sac:
		m.visible = on
	for m in uzak_sac:
		m.visible = _sac_gor()

## Yayın uzaklığında baş ~8 piksel: saçın rengi gövde ağında boyalı, ayrı saç ağı yalnız kabarık saçta çizilir
var _kabarik := false
func _sac_gor() -> bool:
	return not yakin_mi and (not uzak_mi or _kabarik)
# 3.32: yakın çekimde 15 ayrı kafa (tools/players/yuz): ten tonuna göre aday kafalar
const KAFA := [[0, 1, 2, 3, 4, 8, 9], [0, 1, 2, 3, 4, 5, 8, 9], [5, 6, 7, 3, 4, 13], [6, 7, 13, 12, 5], [10, 11, 12, 13, 14], [10, 11, 12, 14]]
const IRIS := [Color(0.115, 0.05, 0.022), Color(0.17, 0.082, 0.032), Color(0.075, 0.032, 0.016), Color(0.20, 0.13, 0.05), Color(0.13, 0.15, 0.075), Color(0.12, 0.20, 0.27)]
var _mq_w: Array = []
## Vuruş kurulumu: windup 0..1 (basılı tutma), kick_wu: vuruş başladığında kurulum miktarı
var windup := 0.0
var windup_pow := 0.5
var windup_in := 0.0
var windup_right := true
var kick_wu := 0.0
var _mq_r: Array = []
## 3.1.0: top sürerken ayak dokunuşu (0..1, maç her kare ayarlar) ve kişiye özgü duruş evresi
var dribble := 0.0
# 3.26: top sürmede dokunuş anı (Match dokunduğunda sıfırlanır) ve dokunan ayak (1 sağ, -1 sol)
var touch_t := 9.0
var touch_side := -1.0
## 3.12: kalecinin hazır duruşu (0..1, yumuşak geçiş): dizler bükük, gövde önde, eller açık
var gk_ready := 0.0
## 3.31: topun model uzayındaki yeri (Match yazar) ve top saklama duruşu (0..1)
var ball_l := Vector3(0, 0.14, 0.45)
var shield := 0.0
var omuz := Vector2.ZERO      # 3.36 ikili mücadele: x rakip solda (+) / sağda (-), y önde (+) / arkada (-); büyüklük = temasın gücü
var hazir := 0.0              # 3.36 oyunda atletik duruş: dizler kırık, gövde önde, kollar hafif açık
## 3.38 beden dili: x duruş no (J_*), y ağırlık. Footballer her adım yumuşatarak yazar, tekrar kaydına girer.
var jest := Vector2.ZERO
## 3.38 topu yumuşatma: x taraf × tür (±1 ayak, ±2 uyluk, ±3 göğüs), y geçen süre (yalnız görünüş, oyunu etkilemez)
var kontrol := Vector2(0.0, 9.0)
var _seed := randf() * TAU

# ------------------------------------------------------------------ kurulum
func build(look: Dictionary, kit: Dictionary, lod := 0, shadows := true) -> void:
	hair_style = clampi(int(look.get("hair_style", 0)), 0, HAIR_STYLES - 1)
	skel = Skeleton3D.new()
	for i in B_COUNT:
		skel.add_bone(BONE_NAMES[i])
	for i in B_COUNT:
		if BONE_PARENT[i] >= 0:
			skel.set_bone_parent(i, BONE_PARENT[i])
		skel.set_bone_rest(i, Transform3D(Basis(), BONE_OFS[i]))
	for i in 6:
		skel.add_bone(EL_AD[i])
		skel.set_bone_parent(B_COUNT + i, EL_ANA[i])
		skel.set_bone_rest(B_COUNT + i, Transform3D(Basis(), global_rest(B_COUNT + i) - global_rest(EL_ANA[i])))
	skel.reset_bone_poses()
	_el_k = Vector2.ZERO
	add_child(skel)
	variant = variant_for(look)
	mats.clear()
	mat = _mat("res://shaders/player.gdshader")
	mesh_inst = _part(_res("res://assets/players/body_%d_1.res" % variant), shadows, mat)
	uzak_inst = _part(_res("res://assets/players/body_%d_2.res" % variant), shadows, mat)
	uzak_inst.visible = false
	uzak_mi = false
	if shadows or lod == 0:
		golge_inst = _part(_res("res://assets/players/body_%d_2.res" % variant), false, golge_mat())
		golge_inst.extra_cull_margin = 2.5
		golge_inst.visible = golge_ac
	if lod == 0:
		# Ayrıntılı gövde yalnız yakın çekimde; oyun kamerasında hafif gövde çizilir (görünmeyen ağ deri hesabı yapmaz)
		near_inst = _part(_res("res://assets/players/body_%d_0.res" % variant), shadows, _mat("res://shaders/player_near.gdshader"))
		var kl: Array = KAFA[clampi(int(look.get("skin", 1)), 0, 5)]
		face_mat = _mat("res://shaders/player_face.gdshader")
		face_inst = _part(_res("res://assets/players/kafa_%d.res" % kl[absi(int(look.get("face", 0)) / 7) % kl.size()]), shadows, face_mat)
		for tn in ["yuz_a", "yuz_b", "yuz_d", "kil"]:
			face_mat.set_shader_parameter(tn if tn != "kil" else "kil_tex", _res("res://assets/players/tex/%s.png" % tn))
		face_mat.set_shader_parameter("kas_tex", _res("res://assets/players/tex/kas.png"))
		face_mat.set_shader_parameter("eye_tex", _res("res://assets/players/tex/eye_brown.png"))
		near_inst.visible = false
		face_inst.visible = false
	yakin_mi = false
	yakin_sac.clear()
	uzak_sac.clear()
	_sac(look, lod, shadows)
	sp("skin_tex", _res(SKIN_TEX[VARIANT_TEX[variant]]))
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	sp("skin_avg", (SKIN_AVG_GL if gl else SKIN_AVG)[VARIANT_TEX[variant]])
	sp("skin_avg_face", (SKIN_AVG_FACE_GL if gl else SKIN_AVG_FACE)[VARIANT_TEX[variant]])
	sp("mouth", Vector2(1.6106, 0.1575))
	sp("lash_tex", _res("res://assets/players/tex/lash.png"))
	sp("eye_tex", _res("res://assets/players/tex/eye_brown.png"))
	sp("boot_tex", _res("res://assets/players/tex/boot.jpg"))
	sp("cloth_tex", _res("res://assets/players/tex/cloth.png"))
	sp("kumas_tex", _res("res://assets/players/tex/kumas.png"))
	sp("kum_yon", -1.0 if hash("kum%d" % int(look.get("face", 0))) % 2 == 0 else 1.0)
	_r.resize(B_COUNT)
	set_kit(kit)
	set_look(look)
	pose("run", 0.0, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)

func set_kit(k: Dictionary) -> void:
	sp("shirt_a", k.get("shirt", Color(0.1, 0.2, 0.7)))
	sp("shirt_b", k.get("shirt2", k.get("trim", Color.WHITE)))
	sp("pattern", int(k.get("pattern", 0)))
	sp("trim", k.get("trim", Color.WHITE))
	sp("shorts_c", k.get("shorts", Color(0.1, 0.1, 0.1)))
	sp("socks_c", k.get("socks", k.get("shirt", Color.BLUE)))
	sp("band_c", k.get("band", k.get("trim", Color.WHITE)))
	sp("boots_c", k.get("boots", Color(0.06, 0.06, 0.07)))
	sp("num_c", k.get("num", k.get("trim", Color.WHITE)))
	sp("num_o", k.get("num_o", k.get("shirt", Color.BLUE).darkened(0.35)))
	sp("crest_a", k.get("crest_a", k.get("trim", Color.WHITE)))
	sp("crest_b", k.get("crest_b", k.get("shirt", Color.BLUE)))
	sp("gloves_c", k.get("gloves", Color(0.93, 0.95, 0.9)))
	var gk: bool = k.get("keeper", false)
	sp("keeper", 1.0 if gk else 0.0)
	sp("long_sleeves", 1.0 if k.get("long_sleeves", gk) else 0.0)

func set_look(l: Dictionary) -> void:
	var sk := clampi(int(l.get("skin", 1)), 0, SKINS.size() - 1)
	var hc := clampi(int(l.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)
	# koyu tende sarı/kızıl saç yok (rastgele eşleşme oyuncak gibi duruyordu)
	if sk >= 3 and hc in [2, 3, 4]:
		hc = 0
	elif sk == 2 and hc == 3:
		hc = 1
	var fr := RandomNumberGenerator.new()
	fr.seed = hash("yuz%d" % int(l.get("face", sk * 31 + hc * 7)))
	# aynı ten içinde kişi başına küçük ton farkı
	sp("skin_c", (SKINS[sk] as Color).lerp(SKINS[mini(sk + 1, 5)], fr.randf() * 0.35))
	sp("hair_c", HAIR_COLORS[hc])
	sp("stubble", [0.92, 0.85, 0.9, 0.95, 0.9, [0.0, 0.45, 0.75][fr.randi() % 3]][clampi(int(l.get("hair_style", 0)), 0, 5)])
	var brd := float(l.get("beard", 0.0))
	sp("beard", brd)
	if face_mat:
		var kr := RandomNumberGenerator.new()
		kr.seed = hash("kas%d" % int(l.get("face", 0)))
		var ks := Vector4.ZERO
		ks[kr.randi() % 4] = 1.0
		face_mat.set_shader_parameter("kas_sec", ks)
		# tam sakal, top sakal, ince çerçeve, bıyık; sakalsızda kirli sakal kişiye göre değişir
		var bicim: int = [0, 0, 0, 1, 1, 2, 0][kr.randi() % 7] if brd > 0.0 else 0
		face_mat.set_shader_parameter("sakal", Vector4([0.0, 0.66, 0.92][0 if brd <= 0.0 else (1 if brd < 0.6 else 2)], bicim, kr.randf_range(0.15, 0.9), 0.0))
		var ir: Array = [0, 1, 2, 0, 1, 3] if sk >= 2 else [0, 1, 3, 4, 5, 1]
		if sk >= 4:
			ir = [2, 2, 0]
		elif hc in [0, 1, 5]:
			ir = [0, 1, 2, 0, 3, 0]        # koyu saçlıda mavi göz yok denecek kadar az
		face_mat.set_shader_parameter("iris_c", IRIS[ir[kr.randi() % ir.size()]])
		face_mat.set_shader_parameter("yas", kr.randf())
		face_mat.set_shader_parameter("cil", kr.randf_range(0.5, 1.0) if sk == 0 and (hc in [3, 4] or kr.randf() < 0.2) else 0.0)
		face_mat.set_shader_parameter("ben", kr.randf_range(0.1, 1.0) if kr.randf() < 0.35 else 0.0)
	var h := float(l.get("height", 1.0))
	# Athletic proportions: taller athletes grow mainly along the vertical axis.
	var breadth := lerpf(0.98, 1.02, smoothstep(0.92, 1.08, h))
	scale = Vector3(breadth, h, breadth)
	# Vücut yapısı: -1 ince … +1 iri (omuz/göğüs genişliği, kol ve uyluk kalınlığı)
	var bd := clampf(float(l.get("build", 0.0)), -1.0, 1.0)
	var sb := 1.0 + 0.06 * bd
	var tb := 1.0 + (0.05 if bd > 0.0 else 0.04) * bd
	skel.set_bone_pose_scale(B_SPINE, Vector3(sb, 1.0, 1.0 + 0.04 * bd))
	skel.set_bone_pose_scale(B_NECK, Vector3(1.0 / sb, 1.0, 1.0 / (1.0 + 0.04 * bd)))
	skel.set_bone_pose_scale(B_HEAD, Vector3.ONE * 1.045)      # 3.33: kafa/boy oranı gerçeğe yakın (yaklaşık 1/7,8)
	for T in [B_THIGH_L, B_THIGH_R]:
		skel.set_bone_pose_scale(T, Vector3(tb, 1.0, tb))
		skel.set_bone_pose_scale(T + 1, Vector3(1.0 / tb, 1.0, 1.0 / tb))

func set_number(n: int, nm := "") -> void:
	var c := plate_cell(nm, n)
	sp("plate", c)
	if c.z > 0.0:
		sp("plate_tex", _plate_tex)

# ---- 3.31 forma arkası levhası: isim + numara (yayındaki gibi). Bütün oyuncular tek dokuyu paylaşır; hücre ilk istendiğinde
# harf levhasından (assets/players/tex/glyphs.png) işlemcide dizilir, telefonda ek çizim geçişi ya da geri okuma yok.
const PL_W := 192
const PL_H := 202
const PL_COLS := 8
const PL_ROWS := 6
static var _plate_img: Image
static var _plate_tex: ImageTexture
static var _plate_cells := {}
static var _plate_dirty := false
static var _gly: Image
static var _gly_m: Dictionary = {}

## Yeni maç: levha boşaltılır (kadrolar değişir).
static func plate_reset() -> void:
	_plate_cells.clear()
	_plate_img = Image.create(PL_W * PL_COLS, PL_H * PL_ROWS, false, Image.FORMAT_RGB8)
	_plate_tex = ImageTexture.create_from_image(_plate_img)

static func plate_cell(nm: String, n: int) -> Vector4:
	if n < 0:
		return Vector4.ZERO
	if _plate_img == null:
		plate_reset()
	var key := "%s|%d" % [nm, n]
	if not _plate_cells.has(key):
		if _plate_cells.size() >= PL_COLS * PL_ROWS:
			return Vector4.ZERO
		var i := _plate_cells.size()
		var o := Vector2i((i % PL_COLS) * PL_W, (i / PL_COLS) * PL_H)
		_plate_draw(o, nm, n)
		_plate_cells[key] = Vector4(float(o.x) / _plate_img.get_width(), float(o.y) / _plate_img.get_height(), float(PL_W) / _plate_img.get_width(), float(PL_H) / _plate_img.get_height())
		_plate_dirty = true
	return _plate_cells[key]

## Hücreler dizildikten sonra dokuya bir kez yüklenir (mipmap ile).
static func plate_flush() -> void:
	if _plate_dirty and _plate_img != null:
		_plate_dirty = false
		var im: Image = _plate_img.duplicate()
		im.generate_mipmaps()
		_plate_tex.set_image(im)

static func _plate_draw(o: Vector2i, nm: String, n: int) -> void:
	if _gly == null:
		_gly = (_res("res://assets/players/tex/glyphs.png") as Texture2D).get_image()
		if _gly.is_compressed():
			_gly.decompress()
		_gly.convert(Image.FORMAT_RGB8)
		_gly_m = (_res("res://assets/players/tex/glyphs.tres") as Resource).get_meta("m")
	# numara
	var ds := str(clampi(n, 0, 99))
	var w := 0
	for c in ds:
		w += int(_gly_m["n" + c][2]) + 1
	var x := o.x + (PL_W - w) / 2
	for c in ds:
		var g: Array = _gly_m["n" + c]
		_plate_img.blit_rect(_gly, Rect2i(g[0], g[1], g[2], g[3]), Vector2i(x, o.y + 58))
		x += int(g[2]) + 1
	# isim (soyadı, büyük harf); uzunsa daraltılır
	if nm == "":
		return
	w = 0
	for c in nm:
		w += int(_gly_m[c][2]) + 2 if _gly_m.has(c) else 9
	var strip := Image.create(maxi(w, 1), 46, false, Image.FORMAT_RGB8)
	x = 0
	for c in nm:
		if _gly_m.has(c):
			var g: Array = _gly_m[c]
			strip.blit_rect(_gly, Rect2i(g[0], g[1], g[2], g[3]), Vector2i(x, 0))
			x += int(g[2]) + 2
		else:
			x += 9
	if w > PL_W - 8:
		strip.resize(PL_W - 8, 46, Image.INTERPOLATE_BILINEAR)
		w = PL_W - 8
	_plate_img.blit_rect(strip, Rect2i(0, 0, w, 46), Vector2i(o.x + (PL_W - w) / 2, o.y + 5))

static func shirt_name(full: String) -> String:
	var a := full.strip_edges().split(" ")
	return a[a.size() - 1].replace("i", "İ").replace("ı", "I").to_upper()

var wet_amount := 0.0
func set_wet(w: float) -> void:
	wet_amount = w
	sp("wet", w)

func set_glow(g: float) -> void:
	sp("glow", g)

## 3.32 saç: kısa kabuk (yanlar, ense) + biçime göre tutam kartları. Bütün kafaların kafa derisi ortak olduğundan saç ağları da ortak.
## Biçim: 0 dokulu kısa, 1 yana taralı, 2 arkaya kabarık, 3 kıvırcık, 4 orta boy dağınık; -1 yalnız kısa kabuk (makineyle kesilmiş), -2 kazınmış.
static func sac_bicim(look: Dictionary) -> int:
	var hs := clampi(int(look.get("hair_style", 0)), 0, HAIR_STYLES - 1)
	var h := absi(hash("sacb%d" % int(look.get("face", 0))))
	if hs == 5:
		return -2
	if int(look.get("skin", 1)) >= 4:
		return [-1, 3, -1, 3, 3][hs] if h % 5 > 0 else 0        # koyu tende düz saç seyrek
	if hs == 0:
		return [0, 0, -1][h % 3]
	return hs

func _sac(look: Dictionary, lod: int, shadows: bool) -> void:
	var b := sac_bicim(look)
	_kabarik = b in [3, 4]
	if b == -2:
		return
	var h := absi(hash("sacu%d" % int(look.get("face", 0))))
	var u := float(h % 100) / 100.0
	var koyu: bool = int(look.get("skin", 1)) >= 4
	var cut: Vector4 = {-1: Vector4(lerpf(0.004, 0.009, u), lerpf(0.0008, 0.0035, u), 0.3, 1.0 if koyu else 0.0), 0: Vector4(0.010, lerpf(0.0012, 0.004, u), 0.5, 0.0),
		1: Vector4(0.011, 0.006, 0.6, 0.0), 2: Vector4(0.009, lerpf(0.001, 0.003, u), 0.5, 0.0), 3: Vector4(0.012, lerpf(0.002, 0.008, u), 0.2, 1.0), 4: Vector4(0.012, 0.010, 0.6, 0.0)}[b]
	var sol: float = {-1: 0.9 if h % 3 > 0 else 0.3, 0: 0.95, 1: 0.25, 2: 1.0, 3: 0.8, 4: 0.0}[b]
	if face_mat:
		face_mat.set_shader_parameter("solma", sol)
	for far in ([0, 1] if lod == 0 else [1]):
		for tur in ([0] if b < 0 else ([0, 1] if far == 0 else [1])):      # uzakta tek çizim: yanları gövdedeki saç boyası kapatır
			var mt := _mat("res://shaders/player_sac.gdshader")
			mt.set_shader_parameter("strand_tex", _res("res://assets/players/tex/strand.png"))
			mt.set_shader_parameter("tutam_tex", _res("res://assets/players/tex/tutam.png"))
			mt.set_shader_parameter("kabuk", (8.0 if far == 0 else 1.0) if tur == 0 else 0.0)
			mt.set_shader_parameter("cut", cut)
			mt.set_shader_parameter("solma", sol)
			var mi := _part(_res("res://assets/players/kabuk_%d.res" % far if tur == 0 else "res://assets/players/sac_%d_%d.res" % [b, far]), shadows and far == 1 and tur == 1, mt)
			if lod == 0:
				(yakin_sac if far == 0 else uzak_sac).append(mi)
				mi.visible = far == 1
			if hair_inst == null or tur == 1:
				hair_inst = mi

## 3.31 Yüz canlılığı: yalnız yakın çekimde (tören, sevinç, tekrar, menü) çalışır; oyun kamerasında hiç maliyeti yok.
## Göz kırpar; golü atan bağırır, kaçıran kaşını çatar, vuruşta ve depar atarken yüzü gerilir. Forma koşuda dalgalanır.
func life(d: float, a: String, spd: float) -> void:
	if near_inst == null:
		return
	var nm := near_inst.material_override as ShaderMaterial
	if not near_cam:
		if expr != Vector4.ZERO or _flut > 0.0:
			expr = Vector4.ZERO
			_flut = 0.0
			face_mat.set_shader_parameter("face_e", expr)
			nm.set_shader_parameter("flutter", 0.0)
		return
	var t := Vector4(0.06 + 0.10 * fmod(absf(_seed) * 3.7, 1.0), 0.0, 0.10 + 0.18 * _uslup(5.3), 0.30 + 0.25 * _uslup(7.7))      # 3.33: göz kapağı kişiye göre hafif inik (faltaşı bakış yok)
	if a.begins_with("cel"):
		var sh := 0.55 + 0.45 * sin(_seed + Time.get_ticks_msec() * 0.0052)
		t = Vector4(0.12, 0.35 + 0.65 * sh, 0.95, 0.0)
	elif a in ["dejected", "fall"]:
		t = Vector4(0.3, 0.12, -0.5, 0.9)
	elif a in ["shot", "volley", "bicycle", "header", "slide", "tackle", "dive", "dive_low", "dive_high", "lob"]:
		t = Vector4(0.2, 0.3, 0.1, 1.0)
	elif spd > 5.0:
		t = Vector4(0.08, 0.3 + 0.12 * sin(_seed + Time.get_ticks_msec() * 0.011), 0.05, 0.45)
	expr = expr.lerp(t, 1.0 - exp(-9.0 * d))
	_blink_t -= d
	if _blink_t < -0.14:
		_blink_t = randf_range(1.6, 4.8)
	var e := expr
	if _blink_t < 0.0:
		e.x = maxf(e.x, sin(-_blink_t / 0.14 * PI))
	face_mat.set_shader_parameter("face_e", e)
	face_mat.set_shader_parameter("head_b", skel.get_bone_global_pose(B_HEAD).basis.orthonormalized())
	_flut = lerpf(_flut, clampf((spd - 1.5) / 6.0, 0.0, 1.0), 1.0 - exp(-5.0 * d))
	nm.set_shader_parameter("flutter", _flut)

func _mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _res(path)
	mats.append(m)
	return m

## Bütün gövde malzemelerine (uzak, yakın, saç) aynı parametreyi yazar.
func sp(k: String, v: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(k, v)

static func global_rest(i: int) -> Vector3:
	if i >= B_COUNT:
		var y: Vector3 = EL_YER[(i - B_COUNT) % 3]
		return y if i < B_COUNT + 3 else Vector3(-y.x, y.y, y.z)
	var p := Vector3.ZERO
	var b := i
	while b >= 0:
		p += BONE_OFS[b]
		b = BONE_PARENT[b]
	return p

static func get_skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in B_COUNT + 6:
			_skin.add_bind(i, Transform3D(Basis(), -global_rest(i)))
	return _skin

# ------------------------------------------------------------------ ağ (CC0 MakeHuman verisinden üretilmiş, assets/players)
# Varyantlar: 0-1 Avrupalı, 2 Akdenizli, 3-4 Afrikalı, 5 Doğu Asyalı (yüz/vücut hatları farklı).
const VARIANT_TEX := [0, 1, 0, 2, 2, 3]
const SKIN_TEX := ["res://assets/players/tex/skin_caucasian_male.jpg", "res://assets/players/tex/skin_caucasian_male2.jpg",
	"res://assets/players/tex/skin_african_male.jpg", "res://assets/players/tex/skin_asian_male.jpg"]
const SKIN_AVG := [Vector3(0.697, 0.362, 0.237), Vector3(0.553, 0.314, 0.218), Vector3(0.197, 0.092, 0.051), Vector3(0.553, 0.314, 0.218)]
const SKIN_AVG_FACE := [Vector3(0.65, 0.24, 0.16), Vector3(0.539, 0.229, 0.163), Vector3(0.071, 0.029, 0.017), Vector3(0.544, 0.233, 0.165)]
# Uyumluluk (GLES) çizicisi doku rengini doğrusala çevirmeden verir: aynı ortalamaların sRGB karşılıkları
const SKIN_AVG_GL := [Vector3(0.851, 0.634, 0.522), Vector3(0.768, 0.594, 0.502), Vector3(0.461, 0.313, 0.23), Vector3(0.768, 0.594, 0.502)]
const SKIN_AVG_FACE_GL := [Vector3(0.819, 0.506, 0.422), Vector3(0.755, 0.502, 0.43), Vector3(0.289, 0.182, 0.134), Vector3(0.759, 0.506, 0.433)]
static var _cache := {}

static func _res(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

static func variant_for(look: Dictionary) -> int:
	var sk := clampi(int(look.get("skin", 1)), 0, 5)
	var f := int(look.get("face", absi(int(look.get("hair_color", 0)) * 7 + int(look.get("hair_style", 0)) * 3 + sk)))
	var opts: Array = [[0, 1, 5], [0, 1, 5, 2], [2, 1, 2], [2, 2, 4], [3, 4], [3, 4]][sk]
	return opts[absi(f) % opts.size()]

func _part(m: Mesh, shadows: bool, mt: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.skin = get_skin()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.material_override = mt
	return mi

## 3.39 parmaklar. k: 1 yumruk, 0 gevşek el (ağın kendi duruşu), -0.35 gergin açık el
var _el_k := Vector2.ZERO
func el_sik(k: Vector2) -> void:
	if k.distance_squared_to(_el_k) < 0.0004:
		return
	_el_k = k
	for e in 2:
		var c: float = k[e]
		for j in 3:
			var x: Vector3 = EL_EKS[j].normalized()
			if e == 1:
				x = Vector3(x.x, -x.y, -x.z)
			var a: float = [-1.05, -1.35, 0.55][j] * c
			skel.set_bone_pose_rotation(B_COUNT + e * 3 + j, Quaternion(x, a))

## Eylem ve duruşa göre parmakların hedefi (x sol, y sağ)
func _el_hedef(a: String, run: float) -> Vector2:
	var k := lerpf(0.02 + 0.12 * _uslup(9.1), 0.45 + 0.2 * _uslup(4.7), clampf(run, 0.0, 1.0))
	var v := Vector2(k, k * 0.85)
	match a:
		"cel_fist", "cel_jump": v = Vector2(1.0, 1.0)
		"cel_arma": v = Vector2(0.2, 0.8)
		"clap", "cel_kucak", "cel_kulak": v = Vector2(-0.12, -0.12)
		"cel_plane", "celebrate", "cel_run", "cel_slide", "fall": v = Vector2(-0.22, -0.22)
		"cel_point": v = Vector2(0.1, 0.1)
		"dive", "dive_low", "dive_high", "catch", "gk_throw", "gk_roll", "throw": v = Vector2(-0.15, -0.15)
		"shot", "volley", "header", "bicycle", "lob": v = Vector2(0.35, 0.25)
	if gk_ready > 0.0:
		v = v.lerp(Vector2(-0.25, -0.25), gk_ready)
	if jest.y > 0.0:
		var h: Vector2 = {J_BELDE: Vector2(0.28, 0.28), J_KAVUSUK: Vector2(-0.20, -0.12), J_TEKEL: Vector2(0.28, 0.28), J_DIZDE: Vector2(-0.12, -0.12), J_ARKADA: Vector2(0.45, 0.2),
			J_ESNE: Vector2(0.2, 0.2), J_ARMA: Vector2(0.1, -0.38), J_ALKIS: Vector2(-0.25, -0.25), J_TER: Vector2(0.15, 0.15), J_FORMA: Vector2(0.95, 0.95),
			J_GOSTER_R: Vector2(0.1, -0.2), J_GOSTER_L: Vector2(-0.2, 0.1), J_ISTE_R: Vector2(0.1, -0.25), J_ISTE_L: Vector2(-0.25, 0.1)}.get(int(jest.x), v)
		v = v.lerp(h, jest.y)
	return v

# ------------------------------------------------------------------ poz
static func _env(k: float, fin: float, fout: float) -> float:
	return smoothstep(0.0, fin, k) * (1.0 - smoothstep(1.0 - fout, 1.0, k))

static func anim_length(a: String) -> float:
	match a:
		"pass": return 0.45
		"shot": return 0.6
		"lob": return 0.56
		"chip": return 0.5
		"volley": return 0.56
		"bicycle": return 1.0
		"header": return 0.5
		"slide": return 0.95
		"tackle": return 0.42
		"dive_low", "dive", "dive_high": return 1.1
		"catch": return 0.5
		"gk_throw": return 0.7
		"gk_roll": return 0.7
		"gk_kick": return 0.55
		"throw": return 0.75
		"trap": return 0.26
		# çalımlar: Match.SKILL_MOVES "dur" ile aynı
		"skill": return 0.46
		"drag": return 0.52
		"cruyff": return 0.56
		"stepover": return 0.6
		"double": return 0.86
		"roulette": return 0.78
		"elastico": return 0.52
		"ballroll": return 0.52
		"feint": return 0.5
		"rainbow": return 0.95
		"fall": return 1.6
		"dejected": return 2.6
		"card": return 1.8
		"celebrate", "cel_run", "cel_slide", "cel_jump", "cel_point", "cel_join", "clap", "cel_plane", "cel_fist", "cel_kulak", "cel_arma", "cel_kucak", "lineup": return 99.0
	return 0.0

## Saf poz. a: eylem, t: eylem süresi, ph: adım evresi, spd: hız, side: eylem tarafı (+1 sağ ayak / sola uçuş),
## ln: eğilme (x dönüş, y ivme), lv: yerel hız (x sola, y ileri), look: baş (x sapma, y eğim), stance: duruş.
func pose(a: String, t: float, ph: float, spd: float, side: float, ln: Vector2, lv: Vector2, look: Vector2, stance: int) -> void:
	var r := _r
	r.fill(Vector3.ZERO)
	var run := clampf(spd / 7.0, 0.0, 1.35)
	var rk := clampf(run / 1.3, 0.0, 1.0)
	var mov := clampf(spd / 1.4, 0.0, 1.0)
	var fw := 1.0
	var lat := 0.0
	if spd > 0.25:
		fw = clampf(lv.y / spd, -1.0, 1.0)
		lat = clampf(lv.x / spd, -1.0, 1.0)
	var s := sin(ph)
	var dirf := 1.0 if fw >= -0.25 else -1.0
	var fwd_amt := clampf(absf(fw) * 1.3, 0.0, 1.0)
	var lat_amt := clampf(absf(lat) * 1.3, 0.0, 1.0) * (1.0 - fwd_amt * 0.6)
	# --- Bacaklar: koşu döngüsü (sol uyluk ph=π/2'de önde)
	var amp := lerpf(0.36, 1.0, rk) * mov
	var sw := amp * fwd_amt * dirf
	var kf := lerpf(0.45, 1.85, rk) * mov * fwd_amt
	var cph := cos(ph + 0.4) * dirf
	var kl := 0.08 + 0.12 * mov + kf * pow(maxf(0.0, cph), 1.5)
	var kr := 0.08 + 0.12 * mov + kf * pow(maxf(0.0, -cph), 1.5)
	var zl := 0.0
	var zr := 0.0
	if lat_amt > 0.01:
		var asd := amp * 0.55 * lat_amt + 0.12 * lat_amt
		if lat > 0.0:
			zl = asd * maxf(0.0, s)
			zr = asd * 0.55 * maxf(0.0, -s)
		else:
			zr = -asd * maxf(0.0, s)
			zl = -asd * 0.55 * maxf(0.0, -s)
		kl += 0.3 * lat_amt * maxf(0.0, s)
		kr += 0.3 * lat_amt * maxf(0.0, -s)
	r[B_THIGH_L] = Vector3(-sw * s, 0.0, zl + 0.02)
	r[B_THIGH_R] = Vector3(sw * s, 0.0, zr - 0.02)
	r[B_SHIN_L] = Vector3(kl, 0.0, 0.0)
	r[B_SHIN_R] = Vector3(kr, 0.0, 0.0)
	# --- Kollar
	var aamp := lerpf(0.28, 0.95, rk) * mov * (0.3 + 0.7 * fwd_amt)
	var abd := 0.1 + 0.08 * run
	r[B_UARM_L] = Vector3(aamp * s * dirf, 0.0, abd)
	r[B_UARM_R] = Vector3(-aamp * s * dirf, 0.0, -abd)
	var el := 0.25 + 1.05 * clampf(run, 0.0, 1.2) * mov
	r[B_FARM_L] = Vector3(-(el + 0.3 * mov * maxf(0.0, -s * dirf)), 0.0, 0.0)
	r[B_FARM_R] = Vector3(-(el + 0.3 * mov * maxf(0.0, s * dirf)), 0.0, 0.0)
	# --- Gövde ve baş
	var lean_f := 0.03 + 0.14 * run * fwd_amt + ln.y * 0.5 - 0.08 * maxf(0.0, -fw) * mov
	var idle := 1.0 - mov
	r[B_ROOT] = Vector3(ln.y * 0.22, 0.0, ln.x * 0.9)
	r[B_HIPS] = Vector3(0.0, -0.14 * sw * s, -0.035 * sin(ph * 0.5) * idle)
	r[B_SPINE] = Vector3(lean_f * 0.6, look.x * 0.12, 0.035 * sin(ph * 0.5) * idle)
	r[B_CHEST] = Vector3(lean_f * 0.4 + 0.022 * sin(ph * 0.9) * idle, 0.22 * sw * s + look.x * 0.15, 0.0)
	r[B_NECK] = Vector3(-lean_f * 0.35, look.x * 0.25, 0.0)
	r[B_HEAD] = Vector3(-lean_f * 0.4 + look.y, look.x * 0.5, 0.0)
	# --- Gerçek hareket yakalama (CMU yürüme/koşu): ileri harekette prosedürel döngünün yerini alır
	var mw := mov * clampf((fw - 0.2) / 0.5, 0.0, 1.0)
	plant[0] = 0.0
	plant[1] = 0.0
	plant_on = false
	if mw > 0.01 and stance == ST_NONE:
		if _mq_w.is_empty():
			_mq_w.resize(B_COUNT)
			_mq_r.resize(B_COUNT)
		Mocap.sample(false, ph, _mq_w)
		Mocap.sample(true, ph, _mq_r)
		var rw := smoothstep(1.8, 4.2, spd)
		for b in range(B_HIPS, B_COUNT):
			var q: Quaternion = (_mq_w[b] as Quaternion).slerp(_mq_r[b], rw)
			if b >= B_UARM_L and b <= B_FARM_R:
				continue
			r[b] = r[b].lerp(q.get_euler(), mw)
		# 3.36: kollar kayıttan yalnız salınım ve dirsek açısını alır. Kayıttaki kol burgusu ince gövdede önkolu gövdenin içine
		# sokuyordu (yandan bakınca kollar güdük görünüyordu); dirsek artık gövdeden açık, önkol öne ve hafif içe.
		for sol in [true, false]:
			var U := B_UARM_L if sol else B_UARM_R
			var ud: Vector3 = (_mq_w[U] as Quaternion).slerp(_mq_r[U], rw) * Vector3.DOWN
			var fd: Vector3 = (_mq_w[U + 1] as Quaternion).slerp(_mq_r[U + 1], rw) * Vector3.DOWN
			var ys := 1.0 if sol else -1.0
			var sal := -atan2(ud.z, -ud.y)
			# 3.38: kişiye göre koşu üslubu: kol salınımı, dirseğin açıklığı ve bükülmesi
			r[U] = r[U].lerp(Vector3(sal * lerpf(1.1, 1.35, rw) * lerpf(0.82, 1.22, _uslup(1.7)) - 0.04, -0.2 * ys, (0.13 + 0.17 * _uslup(2.9) + 0.1 * rw) * ys), mw)
			r[U + 1] = r[U + 1].lerp(Vector3(-maxf(acos(clampf(-fd.y, -1.0, 1.0)) * 0.95 + lerpf(-0.22, 0.28, _uslup(4.3)), 0.35), 0.0, 0.0), mw)
		_plant_legs(r, ph, spd, mw)
		r[B_SPINE] += Vector3((0.12 * run + lerpf(-0.03, 0.05, _uslup(6.1))) * mw, look.x * 0.12 * mw, 0.0)
		r[B_CHEST].y += look.x * 0.15 * mw
		r[B_NECK] += Vector3(-0.05 * run * mw, look.x * 0.25 * mw, 0.0)
		r[B_HEAD] += Vector3(look.y * mw, look.x * 0.5 * mw, 0.0)
	# --- 3.1.0 Dururken doğal duruş: hafif bükük diz ve dirsek, ağırlık bir bacakta, nefes, ara sıra etrafa bakış
	if stance == ST_NONE and (a == "run" or a == "lineup") and idle > 0.01:
		var tt := t + _seed * 3.0
		var shift := sin(tt * 0.35 + _seed) * 0.5 + 0.5          # ağırlık bacağı yavaşça değişir
		var br := sin(tt * 1.9)                                   # nefes
		var w := idle
		r[B_HIPS].z += (shift - 0.5) * 0.09 * w
		r[B_THIGH_L] += Vector3(-0.06 - 0.06 * shift, 0.0, 0.03 * shift) * w
		r[B_THIGH_R] += Vector3(-0.06 - 0.06 * (1.0 - shift), 0.0, -0.03 * (1.0 - shift)) * w
		r[B_SHIN_L].x += (0.1 + 0.14 * shift) * w
		r[B_SHIN_R].x += (0.1 + 0.14 * (1.0 - shift)) * w
		r[B_SPINE].z -= (shift - 0.5) * 0.05 * w
		r[B_CHEST].x += -0.03 * br * w
		r[B_UARM_L] += Vector3(-0.08 + 0.02 * br, 0.0, 0.06) * w
		r[B_UARM_R] += Vector3(-0.08 + 0.02 * br, 0.0, -0.06) * w
		r[B_FARM_L].x -= 0.22 * w
		r[B_FARM_R].x -= 0.22 * w
		r[B_HEAD].y += 0.35 * sin(tt * 0.23 + _seed * 2.0) * pow(absf(sin(tt * 0.23 + _seed * 2.0)), 2.0) * w
	# --- 3.1.0 Top sürme: iki adımda bir öndeki ayak topa dokunur (iç ayakla), baş topa bakar, kollar dengede açılır
	if dribble > 0.01 and stance == ST_NONE and mw > 0.01:
		# 3.26: bacak gerçek dokunuş anında topa uzanır; top hangi taraftaysa o ayak (sağ-sol değişir)
		var env := sin(clampf(touch_t / 0.3, 0.0, 1.0) * PI) * dribble * mw
		# 3.31: ayak topun kendisine uzanır (top erişimdeyse); dokunan ayağın ucu/içi topa değer
		var rt := touch_side >= 0.0
		var bl := ball_l
		if bl.z > 0.05 and bl.z < 0.95 and absf(bl.x) < 0.45:
			_foot_to(r, rt, Vector3(bl.x + (-0.05 if rt else 0.05), 0.1, minf(bl.z, 0.62) - 0.15), env * 0.85, 0.2, 0.25 if rt else -0.25)
		elif not rt:
			r[B_THIGH_L] += Vector3(-0.26 * env, -0.35 * env, 0.05 * env)
			r[B_SHIN_L].x -= 0.35 * env
		else:
			r[B_THIGH_R] += Vector3(-0.26 * env, 0.35 * env, -0.05 * env)
			r[B_SHIN_R].x -= 0.35 * env
		r[B_HEAD].x += 0.18 * dribble * mw
		r[B_UARM_L].z += 0.15 * dribble * mw
		r[B_UARM_R].z -= 0.15 * dribble * mw
	if hazir > 0.01 and stance == ST_NONE and (a == "run" or a == "pass"):
		var hw := hazir * (1.0 - 0.75 * mw)
		r[B_THIGH_L] += Vector3(-0.24, 0.0, 0.07) * hw
		r[B_THIGH_R] += Vector3(-0.24, 0.0, -0.07) * hw
		r[B_SHIN_L].x += 0.46 * hw
		r[B_SHIN_R].x += 0.46 * hw
		r[B_SPINE].x += 0.17 * hw
		r[B_HEAD].x -= 0.13 * hw
		r[B_UARM_L] += Vector3(-0.1, 0.0, 0.2) * hw
		r[B_UARM_R] += Vector3(-0.1, 0.0, -0.2) * hw
		r[B_FARM_L].x -= 0.4 * hw
		r[B_FARM_R].x -= 0.4 * hw
		# koşarken dirsekler gövdeden açık, gövde hızla öne
		var kw := hazir * mw
		r[B_UARM_L].z += (0.1 + 0.08 * run) * kw
		r[B_UARM_R].z -= (0.1 + 0.08 * run) * kw
		r[B_SPINE].x += 0.05 * run * kw
	if kontrol.y < 0.42 and a == "run" and stance == ST_NONE:
		_kontrol_pose(r)
	if jest.y > 0.005 and stance == ST_NONE and a == "run":
		_jest_pose(r, int(jest.x), jest.y * jest.y * (3.0 - 2.0 * jest.y), t, mov)
	if a == "run" and omuz.length_squared() > 0.0004:
		_omuz_pose(r)
	if shield > 0.01 and a == "run":
		_shield_pose(r, shield)
	# --- Duruşlar
	if stance == ST_JOCKEY:
		r[B_THIGH_L] += Vector3(-0.38, 0, 0.06)
		r[B_THIGH_R] += Vector3(-0.38, 0, -0.06)
		r[B_SHIN_L] += Vector3(0.72, 0, 0)
		r[B_SHIN_R] += Vector3(0.72, 0, 0)
		r[B_SPINE].x += 0.26
		r[B_HEAD].x -= 0.22
		r[B_UARM_L] = Vector3(r[B_UARM_L].x * 0.4 - 0.15, 0.0, 0.45)
		r[B_UARM_R] = Vector3(r[B_UARM_R].x * 0.4 - 0.15, 0.0, -0.45)
		r[B_FARM_L] = Vector3(-0.85, 0, 0)
		r[B_FARM_R] = Vector3(-0.85, 0, 0)
	elif stance == ST_GK:
		r[B_THIGH_L] += Vector3(-0.5, 0, 0.1)
		r[B_THIGH_R] += Vector3(-0.5, 0, -0.1)
		r[B_SHIN_L] += Vector3(0.95, 0, 0)
		r[B_SHIN_R] += Vector3(0.95, 0, 0)
		r[B_SPINE].x += 0.32
		r[B_CHEST].x += 0.08
		r[B_HEAD].x -= 0.3
		r[B_UARM_L] = Vector3(-0.6, 0.0, 0.55)
		r[B_UARM_R] = Vector3(-0.6, 0.0, -0.55)
		r[B_FARM_L] = Vector3(-0.7, 0, 0)
		r[B_FARM_R] = Vector3(-0.7, 0, 0)
	elif stance == ST_NONE and gk_ready > 0.01 and a == "run":
		var gw := gk_ready * (1.0 - mw)
		r[B_THIGH_L] += Vector3(-0.5, 0, 0.1) * gw
		r[B_THIGH_R] += Vector3(-0.5, 0, -0.1) * gw
		r[B_SHIN_L].x += 0.95 * gw
		r[B_SHIN_R].x += 0.95 * gw
		r[B_SPINE].x += 0.3 * gw
		r[B_CHEST].x += 0.06 * gw
		r[B_HEAD].x -= 0.26 * gw
		r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.55, 0.0, 0.6), gw)
		r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.55, 0.0, -0.6), gw)
		r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.75, 0, 0), gw)
		r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.75, 0, 0), gw)
	elif stance == ST_HOLD:
		r[B_UARM_L] = Vector3(-0.85, 0.0, 0.22)
		r[B_UARM_R] = Vector3(-0.85, 0.0, -0.22)
		r[B_FARM_L] = Vector3(-1.25, -0.4, 0)
		r[B_FARM_R] = Vector3(-1.25, 0.4, 0)
	# --- Eylemler
	var ground := true
	var jump := 0.0
	var L := anim_length(a)
	if L <= 0.0 and windup > 0.01:
		_windup(r, windup, windup_right, windup_pow, windup_in)
	var k := clampf(t / L, 0.0, 1.0) if L > 0.0 else 0.0
	match a:
		"pass":
			_kick(r, k, side > 0.0, 0.35, 0.0, 0.0, 1.0)
		"shot":
			_kick(r, k, side > 0.0, 1.0, 0.05, 0.45)
		"lob":
			_kick(r, k, side > 0.0, 0.75, 1.0, 0.0)
		"chip":
			_kick(r, k, side > 0.0, 0.45, 0.8, 0.0)
		"volley":
			_kick(r, k, side > 0.0, 1.0, 0.35, 0.0)
			var sd := -1.0 if side > 0.0 else 1.0
			var w := _env(k, 0.12, 0.3)
			r[B_ROOT].z += -sd * 0.35 * w
			r[B_THIGH_R if side > 0.0 else B_THIGH_L].z += sd * 0.55 * w
		"bicycle":
			# Rövaşata: sıçra, gövde geriye yatar; önce destek bacağı (makas), sonra vuran bacak başın üstünden topa → sırt üstü iniş → kalkış
			ground = false
			var T := B_THIGH_R if side > 0.0 else B_THIGH_L
			var P2 := B_THIGH_L if side > 0.0 else B_THIGH_R
			var up := smoothstep(0.0, 0.12, k)
			var fall := smoothstep(0.42, 0.62, k)
			var rise := smoothstep(0.8, 1.0, k)
			var back := up * (1.0 - rise) * lerpf(1.25, 1.5, fall)
			var center := lerpf(0.98, 1.45, up)
			center = lerpf(center, 0.2, fall)
			center = lerpf(center, 0.98, rise)
			hip_off = Vector3(0, center - 0.98, 0)
			r[B_ROOT] = Vector3(-back, 0.0, 0.0)
			r[B_HIPS] = Vector3.ZERO
			r[B_SPINE] = Vector3(0.25 * up * (1.0 - fall), 0.0, 0.0)
			r[B_CHEST] = Vector3(0.2 * up * (1.0 - fall), 0.0, 0.0)
			var kick := sin(clampf((k - 0.02) / 0.4, 0.0, 1.0) * PI)
			var sc := sin(clampf(k / 0.22, 0.0, 1.0) * PI)
			var kneel := sin(rise * PI)
			r[T] = Vector3(-0.3 * up - 2.3 * kick - 1.0 * kneel, 0.0, 0.0)
			r[T + 1] = Vector3(0.6 * (1.0 - kick) * up + 1.5 * kneel, 0.0, 0.0)
			r[T + 2] = Vector3(0.5 * kick, 0.0, 0.0)
			r[P2] = Vector3(-1.5 * sc - 0.4 * fall * (1.0 - rise) - 0.3 * kneel, 0.0, 0.0)
			r[P2 + 1] = Vector3(0.9 * sc + 0.5 * fall * (1.0 - rise) + 0.6 * kneel, 0.0, 0.0)
			r[P2 + 2] = Vector3.ZERO
			var arms := up * (1.0 - rise)
			r[B_UARM_L] = Vector3(-0.4 * arms, 0.0, 1.25 * arms)
			r[B_UARM_R] = Vector3(-0.4 * arms, 0.0, -1.25 * arms)
			r[B_FARM_L] = Vector3(-0.3 * arms, 0, 0)
			r[B_FARM_R] = Vector3(-0.3 * arms, 0, 0)
			r[B_NECK] = Vector3(0.35 * up * (1.0 - fall), 0.0, 0.0)
			r[B_HEAD] = Vector3(0.45 * up * (1.0 - fall), 0.0, 0.0)
		"header":
			# Gerçek kafa vuruşu: çömel → iki ayakla sıçra (dizler yukarı, kollar öne-yana kaldıraç),
			# havada gövde ve boyun geriye gerilir → topa kafa: gövde/boyun öne kırbaçlanır, kollar aşağı-geri çekilir → dizlerle yumuşak iniş.
			var w := _env(k, 0.06, 0.2)
			var load := smoothstep(0.0, 0.14, k) * (1.0 - smoothstep(0.14, 0.24, k))
			var air := clampf((k - 0.16) / 0.62, 0.0, 1.0)
			jump = sin(air * PI) * 0.5 * w
			var tuck := sin(air * PI)
			var arch := smoothstep(0.12, 0.34, k) * (1.0 - smoothstep(0.36, 0.5, k))
			var snap := smoothstep(0.36, 0.5, k) * (1.0 - smoothstep(0.7, 0.95, k))
			var land := smoothstep(0.74, 0.84, k) * (1.0 - smoothstep(0.88, 1.0, k))
			var kn := 0.85 * load + 1.05 * tuck + 0.75 * land
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.45 * load - 0.55 * tuck - 0.5 * land, 0, 0.08), w)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.45 * load - 0.3 * tuck - 0.5 * land, 0, -0.08), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(kn, 0, 0), w)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(kn * 0.85, 0, 0), w)
			r[B_FOOT_L] = r[B_FOOT_L].lerp(Vector3(0.45 * tuck - 0.2 * load, 0, 0), w)
			r[B_FOOT_R] = r[B_FOOT_R].lerp(Vector3(0.45 * tuck - 0.2 * load, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.25 * load - 0.32 * arch + 0.42 * snap + 0.2 * land, 0, 0), w)
			r[B_CHEST] = r[B_CHEST].lerp(Vector3(-0.22 * arch + 0.3 * snap, 0, 0), w)
			r[B_NECK] = r[B_NECK].lerp(Vector3(-0.25 * arch + 0.3 * snap, 0, 0), w)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.1 - 0.15 * arch + 0.35 * snap, 0, 0), w)
			var ar := smoothstep(0.08, 0.3, k) * (1.0 - snap)
			var ax := lerpf(0.25 * load, -0.95, ar) + 0.5 * snap
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(ax, 0, 0.3 + 0.35 * ar + 0.3 * snap), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(ax, 0, -0.3 - 0.35 * ar - 0.3 * snap), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.7 - 0.5 * ar, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.7 - 0.5 * ar, 0, 0), w)
			hip_off.y -= 0.12 * (load + land) * w
		"slide":
			ground = false
			var down := smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(0.74, 1.0, k))
			var lead_r := side > 0.0
			var LT := B_THIGH_R if lead_r else B_THIGH_L
			var TT := B_THIGH_L if lead_r else B_THIGH_R
			var sd := -1.0 if lead_r else 1.0
			hip_off = Vector3(0, -0.76 * down, 0)
			r[B_HIPS] = r[B_HIPS].lerp(Vector3(-1.05, 0, sd * 0.12), down)
			r[LT] = r[LT].lerp(Vector3(-0.48, 0, sd * 0.05), down)
			r[LT + 1] = r[LT + 1].lerp(Vector3(0.05, 0, 0), down)
			r[LT + 2] = r[LT + 2].lerp(Vector3(0.3, 0, 0), down)
			r[TT] = r[TT].lerp(Vector3(-0.05, 0, -sd * 0.38), down)
			r[TT + 1] = r[TT + 1].lerp(Vector3(2.45, 0, 0), down)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.42, 0, 0), down)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.35, 0, 0), down)
			var arm_b := B_UARM_L if lead_r else B_UARM_R
			var arm_f := B_UARM_R if lead_r else B_UARM_L
			r[arm_b] = r[arm_b].lerp(Vector3(0.7, 0, -sd * 0.5), down)
			r[arm_b + 1] = r[arm_b + 1].lerp(Vector3(-0.1, 0, 0), down)
			r[arm_f] = r[arm_f].lerp(Vector3(-1.0, 0, sd * 0.6), down)
		"tackle":
			var w := _env(k, 0.15, 0.35)
			var rr := side > 0.0
			var T := B_THIGH_R if rr else B_THIGH_L
			var P := B_THIGH_L if rr else B_THIGH_R
			var sd := -1.0 if rr else 1.0
			var reach := sin(clampf(k / 0.6, 0.0, 1.0) * PI * 0.5)
			r[T] = r[T].lerp(Vector3(-0.95 * reach, 0, sd * 0.28), w)
			r[T + 1] = r[T + 1].lerp(Vector3(0.15, 0, 0), w)
			r[T + 2] = r[T + 2].lerp(Vector3(-0.3, 0, 0), w)
			r[P] = r[P].lerp(Vector3(0.1, 0, 0), w)
			r[P + 1] = r[P + 1].lerp(Vector3(0.75, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.35, 0, -sd * 0.12), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.3, 0, 0.55), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.3, 0, -0.55), w)
		"dive_low", "dive", "dive_high":
			# Kaleci plonjonu: yüklenme (çömel, yan adım) → dalış tarafındaki bacakla itiş → gövde yatay, iki el birlikte topa →
			# önce eller/ön kol, sonra kalça yere → yan yatış → dizlerin üstünden kalkış.
			ground = false
			var h := 0.0 if a == "dive_low" else (0.55 if a == "dive" else 1.0)
			var sd := signf(side) if side != 0.0 else 1.0
			var near := B_THIGH_R if sd < 0.0 else B_THIGH_L
			var far := B_THIGH_L if sd < 0.0 else B_THIGH_R
			var arm_n := B_UARM_R if sd < 0.0 else B_UARM_L
			var arm_f := B_UARM_L if sd < 0.0 else B_UARM_R
			var load := smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.1, 0.18, k))
			var up := smoothstep(0.1, 0.26, k)
			var air := up * (1.0 - smoothstep(0.46, 0.6, k))
			var lie := smoothstep(0.46, 0.6, k) * (1.0 - smoothstep(0.72, 0.86, k))
			var rise := smoothstep(0.72, 1.0, k)
			var kneel := sin(smoothstep(0.72, 1.0, k) * PI)
			var flat := lerpf(1.42, 1.2, h * 0.6)
			var roll := -sd * (flat * up * (1.0 - rise) + 0.12 * load)
			var c_air := lerpf(0.42, 1.3, h)
			var center := 0.98 - 0.16 * load
			center = lerpf(center, c_air, air)
			center = lerpf(center, 0.24, lie)
			center = lerpf(center, 0.98 - 0.35 * kneel, rise)
			hip_off = Vector3(0, center - 0.98, 0)
			r[B_HIPS] = Vector3(0.12 * up * (1.0 - rise), 0.0, roll)
			r[B_SPINE] = Vector3(0.18 * load + 0.08 * air, -sd * 0.12 * air, roll * 0.1)
			r[B_CHEST] = Vector3(0.0, -sd * 0.1 * air, 0.0)
			# kollar: hazır (göğüs önü) → başın üstünden ikisi birlikte topa → yere inişte topu göğse alır
			var reach := air
			var hug := lie
			r[arm_n] = Vector3(-0.7 * load - 2.75 * reach - 1.0 * hug, 0.0, sd * (0.45 * load - 0.08 * reach))
			r[arm_f] = Vector3(-0.7 * load - 2.55 * reach - 1.1 * hug, 0.0, -sd * (0.45 * load + 0.18 * reach))
			r[arm_n + 1] = Vector3(-0.6 * load - 0.15 * reach - 1.3 * hug, 0, 0)
			r[arm_f + 1] = Vector3(-0.6 * load - 0.3 * reach - 1.3 * hug, 0, 0)
			# bacaklar: yüklenme çömelmesi, iten bacak gergin, diğeri dizden kırık; kalkışta diz çökme
			r[near] = Vector3(-0.5 * load - 0.1 * air - 0.25 * lie - 1.0 * kneel, 0, sd * (0.25 * load + 0.3 * air))
			r[near + 1] = Vector3(0.9 * load + 0.08 * air + 0.3 * lie + 1.6 * kneel, 0, 0)
			r[far] = Vector3(-0.5 * load - 0.55 * air - 0.6 * lie - 0.2 * kneel, 0, sd * 0.15 * air)
			r[far + 1] = Vector3(0.9 * load + 0.95 * air + 1.0 * lie + 0.6 * kneel, 0, 0)
			r[near + 2] = Vector3(0.4 * air - 0.3 * load, 0, 0)
			r[far + 2] = Vector3(0.3 * air - 0.3 * load, 0, 0)
			r[B_NECK] = Vector3(0.0, -sd * 0.2 * air, 0.0)
			r[B_HEAD] = Vector3(0.15 * load, -sd * 0.25 * air, -roll * 0.2)
		"catch":
			var w := _env(k, 0.12, 0.3)
			var hgt := clampf(side, 0.0, 1.0)
			var ax := -(0.9 + 1.5 * hgt)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(ax, 0, 0.18), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(ax, 0, -0.18), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.35, -0.3, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.35, 0.3, 0), w)
			var crouch := (1.0 - hgt) * 0.9
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.45 * crouch, 0, 0.08), w)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.45 * crouch, 0, -0.08), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.95 * crouch, 0, 0), w)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.95 * crouch, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.3 * crouch, 0, 0), w)
			jump = 0.25 * hgt * sin(k * PI)
		"gk_throw", "gk_roll":
			var w := _env(k, 0.1, 0.25)
			var under := a == "gk_roll"
			var q := smoothstep(0.0, 0.5, k)
			var rel := smoothstep(0.45, 0.65, k)
			if under:
				r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(lerpf(0.0, 0.9, q) - 1.6 * rel, 0, -0.1), w)
				r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.7, 0, 0.05), w)
				r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(1.0, 0, 0), w)
				r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(0.35, 0, 0), w)
				r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(1.2, 0, 0), w)
				r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.55, 0, 0), w)
			else:
				r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(lerpf(-1.2, -2.9, q) + 2.2 * rel, 0, -0.25), w)
				r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-1.2 * (1.0 - rel), 0, 0), w)
				r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-1.2, 0, 0.3), w)
				r[B_SPINE] = r[B_SPINE].lerp(Vector3(lerpf(-0.25, 0.35, rel), 0.4 * (1.0 - rel), 0), w)
		"gk_kick":
			_kick(r, k, true, 0.9, 0.9, 0.0)
			var w := _env(k, 0.1, 0.3)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.8, 0, 0.4), w)
		"throw":
			var w := _env(k, 0.1, 0.22)
			var q := smoothstep(0.0, 0.5, k)
			var rel := smoothstep(0.5, 0.68, k)
			var ax := lerpf(-1.0, -3.35, q) + 2.4 * rel
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(ax, 0, 0.22), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(ax, 0, -0.22), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-1.1 * (1.0 - rel) * q, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-1.1 * (1.0 - rel) * q, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(lerpf(-0.32, 0.3, rel), 0, 0), w)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.3, 0, 0.04), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.35, 0, 0), w)
		"trap":
			var w := _env(k, 0.2, 0.4)
			var T := B_THIGH_R if side > 0.0 else B_THIGH_L
			r[T] = r[T].lerp(Vector3(-0.4, 0, 0), w)
			r[T + 1] = r[T + 1].lerp(Vector3(0.55, 0, 0), w)
			r[T + 2] = r[T + 2].lerp(Vector3(-0.35, 0, 0), w)
		"feint", "stepover", "double", "ballroll", "skill", "roulette", "elastico", "drag", "cruyff", "rainbow":
			_skill_pose(r, a, k, side)
		"fall" when absf(side) > 1.5:
			# 3.38: sırtüstü düşer, darbe alan bacağını iki eliyle tutup yuvarlanır, sonra kalkar
			ground = false
			var down := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.78, 1.0, k))
			var tut := smoothstep(0.24, 0.42, k) * (1.0 - smoothstep(0.7, 0.85, k))
			var sag := side > 0.0
			var T := B_THIGH_R if sag else B_THIGH_L
			var P := B_THIGH_L if sag else B_THIGH_R
			var yn := -1.0 if sag else 1.0
			var sal := sin(t * 5.5) * 0.28 * tut
			hip_off = Vector3(0, -0.84 * down, 0)
			r[B_HIPS] = r[B_HIPS].lerp(Vector3(-1.3, 0.0, yn * 0.25 + sal), down)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.3 * tut, 0, 0), down)
			r[B_CHEST] = r[B_CHEST].lerp(Vector3(0.25 * tut, 0, 0), down)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.35, 0.25 * yn, 0), down)
			r[T] = r[T].lerp(Vector3(-0.3 - 1.25 * tut, 0, yn * 0.05), down)
			r[T + 1] = r[T + 1].lerp(Vector3(0.5 + 1.2 * tut, 0, 0), down)
			r[P] = r[P].lerp(Vector3(-0.35, 0, -yn * 0.12), down)
			r[P + 1] = r[P + 1].lerp(Vector3(0.75, 0, 0), down)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.4, 0, 0.7), down)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.4, 0, -0.7), down)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.5, 0, 0), down)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.5, 0, 0), down)
			var kaval: Vector3 = _gogus_ters(r) * ((BONE_OFS[T] as Vector3) + Basis.from_euler(r[T]) * (Vector3(0, -L_THIGH, 0) + Basis.from_euler(r[T + 1]) * Vector3(0, -0.12, 0.07)))
			_el_to(r, true, kaval + Vector3(0.05, 0.03, 0), Vector3(1.0, -0.4, 0.0), tut)
			_el_to(r, false, kaval + Vector3(-0.05, -0.03, 0), Vector3(-1.0, -0.4, 0.0), tut)
		"fall":
			ground = false
			var down := smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.72, 1.0, k))
			hip_off = Vector3(0, -0.8 * down, 0)
			r[B_HIPS] = r[B_HIPS].lerp(Vector3(1.42, 0, side * 0.2), down)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(-0.15, 0, 0), down)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.55, 0.3, 0), down)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-1.45, 0, 0.35), down)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-1.2, 0, -0.45), down)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.5, 0, 0), down)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.7, 0, 0), down)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(0.05, 0, 0.08), down)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.2, 0, -0.05), down)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.2, 0, 0), down)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.9, 0, 0), down)
		"dejected":
			var w := _env(k, 0.1, 0.2)
			# 3.38: kimi ellerini başına koyar, kimi eller belde başını eğer
			for sol in [true, false]:
				var yn := 1.0 if sol else -1.0
				if _uslup(8.1) < 0.6:
					_el_to(r, sol, Vector3(yn * 0.12, 0.40, 0.035), Vector3(yn, 0.1, 0.25), w, Vector3(0.0, 0.0, yn * 0.75))
				else:
					_el_to(r, sol, Vector3(yn * 0.175, -0.255, 0.035), Vector3(yn, -0.1, -0.55), w, Vector3(0.0, yn * 0.5, yn * -0.75))
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.35 + 0.1 * sin(t * 2.0), 0.2 * sin(t * 1.3), 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.12, 0, 0), w)
		"card":
			var w := _env(k, 0.12, 0.2)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-3.05, 0.0, -0.08), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.05, 0, 0), w)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.1, 0, 0), w)
		"celebrate", "cel_run":
			r[B_UARM_L] = Vector3(-0.15, 0.0, 1.45)
			r[B_UARM_R] = Vector3(-0.15, 0.0, -1.45)
			r[B_FARM_L] = Vector3(-0.1, 0, 0)
			r[B_FARM_R] = Vector3(-0.1, 0, 0)
			r[B_ROOT].z += 0.2 * sin(t * 2.2)
			r[B_HEAD].x -= 0.25
		"cel_slide":
			var q := smoothstep(0.0, 0.25, t)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(0.25, 0, 0.12), q)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(0.25, 0, -0.12), q)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(1.75, 0, 0), q)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(1.75, 0, 0), q)
			r[B_FOOT_L] = Vector3(0.6, 0, 0)
			r[B_FOOT_R] = Vector3(0.6, 0, 0)
			var pump := maxf(0.0, sin(t * 6.0)) * smoothstep(1.2, 1.5, t)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(-0.42 + 0.2 * pump, 0, 0), q)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.5, 0, 0), q)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-2.6 + pump * 0.6, 0, 0.55), q)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-2.6 + pump * 0.6, 0, -0.55), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.3 - pump, 0, 0), q)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.3 - pump, 0, 0), q)
		"cel_jump":
			var hop := absf(sin(t * 4.2))
			jump = hop * 0.32
			r[B_UARM_R] = Vector3(-2.95 + 0.3 * hop, 0, -0.15)
			r[B_FARM_R] = Vector3(-0.2, 0, 0)
			r[B_UARM_L] = Vector3(-0.6, 0, 0.5)
			r[B_FARM_L] = Vector3(-1.6, 0, 0)
			r[B_THIGH_L].x -= 0.4 * hop
			r[B_SHIN_L].x += 0.9 * hop
			r[B_HEAD].x -= 0.3
		"cel_point":
			r[B_UARM_L] = Vector3(-2.95, 0, 0.18)
			r[B_UARM_R] = Vector3(-2.95, 0, -0.18)
			r[B_FARM_L] = Vector3(-0.08, 0, 0)
			r[B_FARM_R] = Vector3(-0.08, 0, 0)
			r[B_HEAD].x -= 0.55
			r[B_SPINE].x -= 0.12
		"cel_join":
			var hop := absf(sin(t * 3.6 + float(get_instance_id() % 7)))
			jump = hop * 0.18
			r[B_UARM_L] = Vector3(-2.3 + 0.4 * hop, 0, 0.65)
			r[B_UARM_R] = Vector3(-2.3 + 0.4 * hop, 0, -0.65)
			r[B_FARM_L] = Vector3(-0.4, 0, 0)
			r[B_FARM_R] = Vector3(-0.4, 0, 0)
		"lineup":
			# Tören dizilişi: eller arkada birleşik, göğüs dik, baş hafif yukarı
			r[B_UARM_L] = Vector3(0.24, -1.2, 0.02)
			r[B_UARM_R] = Vector3(0.24, 1.2, -0.02)
			r[B_FARM_L] = Vector3(-1.2, 0.0, 0.0)
			r[B_FARM_R] = Vector3(-1.2, 0.0, 0.0)
			r[B_CHEST].x -= 0.05
			r[B_HEAD].x -= 0.05
		"cel_plane":
			# Uçak: kollar iki yana açık, gövde dönüşe yatar
			var bank := sin(t * 1.4) * 0.35
			r[B_UARM_L] = Vector3(-0.1, 0.0, 1.5 + bank * 0.3)
			r[B_UARM_R] = Vector3(-0.1, 0.0, -1.5 + bank * 0.3)
			r[B_FARM_L] = Vector3(-0.05, 0, 0)
			r[B_FARM_R] = Vector3(-0.05, 0, 0)
			r[B_ROOT].z += bank
			r[B_HEAD].z -= bank * 0.5
		"cel_fist":
			# Taraftara dönük yumruk sallama: gövde öne bükülür, iki kol bükülü aşağı çekilir, bağırır
			var pump := absf(sin(t * 5.0))
			var q := smoothstep(0.0, 0.3, t)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.25 + 0.1 * pump, 0, 0), q)
			r[B_CHEST] = r[B_CHEST].lerp(Vector3(0.1, 0, 0), q)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.45, 0, 0), q)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(0.15 - 0.35 * pump, 0.0, 0.3), q)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(0.15 - 0.35 * pump, 0.0, -0.3), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-1.75 - 0.3 * pump, 0, 0), q)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-1.75 - 0.3 * pump, 0, 0), q)
			var ql := q * (1.0 - mov)      # koşarken bacaklar koşu döngüsünde kalır
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.35, 0, 0.12), ql)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.35, 0, -0.12), ql)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.6, 0, 0), ql)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.6, 0, 0), ql)
		"cel_kulak":
			# Tribüne kulak verme: bir el kulakta, öbür kol açık
			var q := smoothstep(0.0, 0.3, t)
			_el_to(r, false, Vector3(-0.155, 0.27, 0.05), Vector3(-1.0, -0.9, 0.1), q, Vector3(0, 0.6, 0))
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.35, 0, 0.95 + 0.1 * sin(t * 3.0)), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.35, 0, 0), q)
			r[B_HEAD] += Vector3(-0.08, 0.35, -0.12) * q
			r[B_SPINE].x += 0.1 * q
		"cel_arma":
			# Göğsündeki armayı yumruklar, sonra kolunu tribüne uzatır
			var q := smoothstep(0.0, 0.25, t)
			var cev := smoothstep(1.3, 1.6, fmod(t, 3.0)) * (1.0 - smoothstep(2.7, 3.0, fmod(t, 3.0)))
			var vur := maxf(0.0, sin(t * 9.0)) * (1.0 - cev)
			_el_to(r, false, Vector3(0.05, 0.03, 0.17 + 0.07 * vur), Vector3(-1.0, -0.3, 0.1), q)
			_el_yon(r, false, Vector3(1.0, 0.35, -0.05), Vector3(0.0, 0.0, -1.0), q * (1.0 - cev))
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-1.9, 0, -0.5), q * cev)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.15, 0, 0), q * cev)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.25, 0, 0.5), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-1.2, 0, 0), q)
			r[B_HEAD].x -= 0.2 * q
		"cel_kucak":
			# Kollarını arkadaşlarına açar
			var q := smoothstep(0.0, 0.3, t)
			var sl := 0.12 * sin(t * 3.4)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.75, 0, 1.0 + sl), q)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.75, 0, -1.0 - sl), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.45, 0, 0), q)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.45, 0, 0), q)
			r[B_SPINE].x -= 0.1 * q
			r[B_HEAD].x -= 0.18 * q
		"arms_crossed":
			r[B_UARM_L] = Vector3(-0.55, 0.0, 0.42)
			r[B_UARM_R] = Vector3(-0.55, 0.0, -0.42)
			r[B_FARM_L] = Vector3(-1.5, -1.1, 0.0)
			r[B_FARM_R] = Vector3(-1.5, 1.1, 0.0)
			r[B_CHEST] = r[B_CHEST] + Vector3(-0.04 + 0.015 * sin(t * 1.6), 0, 0)
			r[B_HEAD] = Vector3(-0.06, look.x, 0.0)
		"clap":
			var cl := absf(sin(t * 9.0))
			r[B_UARM_L] = Vector3(-1.05, -0.2, 0.3 * cl + 0.05)
			r[B_UARM_R] = Vector3(-1.05, 0.2, -0.3 * cl - 0.05)
			r[B_FARM_L] = Vector3(-0.7, -0.5, 0)
			r[B_FARM_R] = Vector3(-0.7, 0.5, 0)
	# --- Ayak tabanı zemine paralel + kalça yüksekliği (yere basan bacak)
	var ab := r[B_ROOT].x + r[B_HIPS].x
	for leg in 2:
		var T := B_THIGH_L if leg == 0 else B_THIGH_R
		if r[T + 2] == Vector3.ZERO:
			var tot: float = ab + r[T].x + r[T + 1].x
			r[T + 2] = Vector3(-tot * 0.85 - 0.08 * mov * maxf(0.0, (cph if leg == 0 else -cph)), 0.0, 0.0)
	if ground:
		var reqs := [0.0, 0.0]
		for leg in 2:
			var T := B_THIGH_L if leg == 0 else B_THIGH_R
			var th: float = ab + r[T].x
			var cz := cos(r[T].z + r[B_HIPS].z + r[B_ROOT].z)
			reqs[leg] = (L_THIGH * cos(th) + L_SHIN * cos(th + r[T + 1].x)) * cz - LEG
		var base := maxf(reqs[0], reqs[1])
		# 3.8: koşuda kalça yüksekliği basış eğrisinden (ortada en alçak), iki ayak havadayken (uçuş) yüksek tutulur;
		# en alçak ayak yere çekilmez (yerde kayan ayak olmaz)
		if plant_on:
			var pl := 0 if plant[0] >= plant[1] else 1
			var want := lerpf(-0.012, plant_base[pl], smoothstep(0.3, 0.95, plant[pl]))
			var other: float = reqs[1 - pl] if plant[pl] > 0.5 else -INF
			base = maxf(want, other)
		var bob := run * fwd_amt * (0.05 * absf(s) - 0.02)
		hip_off = Vector3(0.0, maxf(base, base + bob) + jump, 0.0)
		if plant_on and a == "run" and stance == ST_NONE and jump == 0.0:
			_anchor_support(r, ph, spd, lv)
	for i in B_COUNT:
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(r[i]))
	skel.set_bone_pose_position(B_HIPS, _rest_hips + hip_off)
	if yakin_mi:
		el_sik(_el_hedef(a, run))

## Basan kramponu koşu yönünde sabitle. Kalça dönüşü ve çapraz hareket, yalnız
## diz bükülerek giderilemez. Son kalça yüksekliğinden sonra iki ekseni birlikte çöz.
func _anchor_support(r: PackedVector3Array, ph: float, spd: float, lv: Vector2) -> void:
	var leg := 0 if plant[0] >= plant[1] else 1
	var w: float = plant[leg] * (1.0 - smoothstep(0.36,0.65,absf(lv.x)/maxf(spd,0.01)))
	if w <= 0.005: return
	# Vuruş, topu yumuşatma ve çalım sırasında ayak hedefini top belirler.
	w *= 1.0 - maxf(maxf(shield,windup),clampf(omuz.length(),0.0,1.0))
	if (touch_side >= 0.0) == (leg == 1) and touch_t < 0.3:
		w *= 1.0 - dribble * sin(PI * clampf(touch_t / 0.3,0.0,1.0))
	if kontrol.y < 0.5:
		w *= smoothstep(0.24,0.5,kontrol.y)
	if w <= 0.005: return
	var d := wrapf(ph - 3.4 - leg * PI, -PI, PI)
	var rate := 4.6 + 0.75 * spd
	var along := d / rate
	# Gövde eğilince kalça yer değiştirir. Yanal basış aralığı kalçadan dar tutulur.
	var root := Quaternion.from_euler(r[B_ROOT]) * (_rest_hips + hip_off)
	var side := 1.0 if leg == 0 else -1.0
	var sole := Vector3(root.x + 0.073 * side - lv.x * along, 0.076, root.z - 0.03 - lv.y * along)
	_foot_to(r, leg == 1, sole, w)

## 3.31 İki kemikli ters kinematik: ayak bileğini model uzayındaki t noktasına götürür (w ağırlık). toe: ayak ucu eğimi (+ aşağı).
func _foot_to(r: PackedVector3Array, right: bool, t: Vector3, w: float, toe := 0.0, yaw := 0.0) -> void:
	if w <= 0.001:
		return
	var T := B_THIGH_R if right else B_THIGH_L
	var hb := Quaternion.from_euler(r[B_ROOT]) * Quaternion.from_euler(r[B_HIPS])
	var hip := Quaternion.from_euler(r[B_ROOT]) * (_rest_hips + Vector3(0, hip_off.y, 0)) + hb * (BONE_OFS[T] as Vector3)
	var v := hb.inverse() * (t - hip)
	var L := clampf(v.length(), 0.3, L_THIGH + L_SHIN - 0.01)
	v = v.normalized() * L
	var kn := acos(clampf((L * L - L_THIGH * L_THIGH - L_SHIN * L_SHIN) / (2.0 * L_THIGH * L_SHIN), -1.0, 1.0))
	var ly := L_THIGH + L_SHIN * cos(kn)
	var zr := asin(clampf(v.x / ly, -0.95, 0.95))
	var ang := atan2(-L_SHIN * sin(kn), -ly * cos(zr))
	var xr := wrapf(atan2(v.z, v.y) - ang, -PI, PI)
	r[T] = r[T].lerp(Vector3(xr, yaw, zr), w)
	r[T + 1] = r[T + 1].lerp(Vector3(kn, 0.0, 0.0), w)
	r[T + 2] = r[T + 2].lerp(Vector3(-(xr + kn) * 0.85 + toe, yaw * 0.5, 0.0), w)

## 3.38: kişiye özgü, değişmeyen 0..1 sayı (koşu üslubu, duruş seçimi)
func _uslup(k: float) -> float:
	return fposmod(_seed * k, 1.0)

## 3.38 kol için iki kemikli ters kinematik: bileği göğüs uzayındaki h noktasına götürür. d: dirseğin baktığı yön, el: elin bileğe göre dönüşü.
func _el_to(r: PackedVector3Array, sol: bool, h: Vector3, d: Vector3, w: float, el := Vector3.ZERO) -> void:
	var U := B_UARM_L if sol else B_UARM_R
	var v := h - (BONE_OFS[U] as Vector3)
	var L := clampf(v.length(), 0.1, 0.522)
	var n := v.normalized()
	var p := (d - n * d.dot(n)).normalized()
	var x := (L * L + 0.27 * 0.27 - 0.26 * 0.26) / (2.0 * L)
	var e := n * x + p * sqrt(maxf(0.0, 0.27 * 0.27 - x * x))
	var ud := e / 0.27
	var fd := (n * L - e) / 0.26
	var z := (fd - ud * fd.dot(ud)).normalized()
	var q := Basis((-ud).cross(z), -ud, z).get_rotation_quaternion()
	r[U] = Quaternion.from_euler(r[U]).slerp(q, w).get_euler()
	r[U + 1] = r[U + 1].lerp(Vector3(-acos(clampf(ud.dot(fd), -1.0, 1.0)), 0.0, 0.0), w)
	r[U + 2] = r[U + 2].lerp(el, w)

## 3.39 Elin yönü (göğüs uzayında): yon parmakların gittiği, avuc avucun baktığı yön. Dönüşün yarısını ön kol alır (bilek burulmaz).
func _el_yon(r: PackedVector3Array, sol: bool, yon: Vector3, avuc: Vector3, w: float) -> void:
	var U := B_UARM_L if sol else B_UARM_R
	var y := -yon.normalized()
	var x := (avuc - y * y.dot(avuc)).normalized() * (-1.0 if sol else 1.0)
	var h := Basis(x, y, x.cross(y))
	var kol := Basis.from_euler(r[U]) * Basis.from_euler(r[U + 1])
	var q := (kol.inverse() * h).get_rotation_quaternion()
	var bur := wrapf(2.0 * atan2(q.y, q.w), -PI, PI) * 0.5
	var on := Basis.from_euler(r[U + 1]) * Basis(Vector3.UP, bur)
	var el := (Basis.from_euler(r[U]) * on).inverse() * h
	r[U + 1] = Quaternion.from_euler(r[U + 1]).slerp(on.get_rotation_quaternion(), w).get_euler()
	r[U + 2] = Quaternion.from_euler(r[U + 2]).slerp(el.get_rotation_quaternion(), w).get_euler()

## Kalça uzayından göğüs uzayına (el hedefi bacaktaysa)
func _gogus_ters(r: PackedVector3Array) -> Transform3D:
	return (Transform3D(Basis.from_euler(r[B_SPINE]), BONE_OFS[B_SPINE]) * Transform3D(Basis.from_euler(r[B_CHEST]), BONE_OFS[B_CHEST])).affine_inverse()

## Ağırlık bir bacakta (y > 0 sol): kalça o yana kayar, öbür diz kırılır, omuzlar ters eğilir
func _agirlik(r: PackedVector3Array, y: float, w: float) -> void:
	var F := B_THIGH_R if y > 0.0 else B_THIGH_L
	var D := B_THIGH_L if y > 0.0 else B_THIGH_R
	var s := signf(y)
	var g := absf(y) * w
	r[B_HIPS].z += 0.085 * s * g
	r[D].z -= 0.085 * s * g
	r[D + 2].z -= 0.0
	r[F] += Vector3(-0.2, -0.22 * s, -0.17 * s - 0.0) * g
	r[F + 1].x += 0.3 * g
	r[B_SPINE].z -= 0.10 * s * g
	r[B_CHEST].z -= 0.03 * s * g
	r[B_HEAD].z += 0.05 * s * g

## 3.38 beden dili duruşları (oyun durunca, menüde, topu isterken). w ağırlık, yur: yürüme miktarı (bacaklara dokunulmaz)
func _jest_pose(r: PackedVector3Array, n: int, w: float, t: float, yur: float) -> void:
	var dur := w * (1.0 - yur)
	var tt := t + _seed * 3.0
	var nf := sin(tt * 1.7)                                   # nefes
	var yan := 1.0 if _uslup(3.3) > 0.5 else -1.0
	match n:
		J_BELDE:
			_agirlik(r, yan * 0.55, dur)
			for sol in [true, false]:
				var s := 1.0 if sol else -1.0
				_el_to(r, sol, Vector3(s * 0.205, -0.235 + 0.004 * nf, -0.035), Vector3(s, -0.1, -0.45), w)
				_el_yon(r, sol, Vector3(-s * 0.32, -0.42, 1.0), Vector3(-s, 0.0, -0.3), w)
			r[B_CHEST].x -= 0.03 * w
		J_KAVUSUK:
			_agirlik(r, yan * 0.35, dur)
			_el_to(r, true, Vector3(-0.055, -0.055 + 0.004 * nf, 0.180), Vector3(0.75, -1.0, 0.1), w)
			_el_yon(r, true, Vector3(-1.0, 0.2, -0.05), Vector3(0.0, -0.15, -1.0), w)
			_el_to(r, false, Vector3(0.05, -0.010 + 0.004 * nf, 0.228), Vector3(-0.75, -1.0, 0.1), w)
			_el_yon(r, false, Vector3(1.0, 0.05, -0.12), Vector3(0.0, -0.1, -1.0), w)
			r[B_CHEST].x -= 0.05 * w
			r[B_HEAD].x -= 0.03 * w
		J_TEKEL:
			_agirlik(r, yan * 1.0, dur)
			var sol := yan > 0.0
			_el_to(r, sol, Vector3(yan * 0.205, -0.235, -0.035), Vector3(yan, -0.1, -0.45), w)
			_el_yon(r, sol, Vector3(-yan * 0.32, -0.42, 1.0), Vector3(-yan, 0.0, -0.3), w)
			var O := B_UARM_R if sol else B_UARM_L
			r[O] = r[O].lerp(Vector3(0.02 + 0.02 * nf, 0.0, -yan * 0.14), w)
			r[O + 1] = r[O + 1].lerp(Vector3(-0.3, 0, 0), w)
		J_DIZDE:
			r[B_SPINE].x += 0.62 * w
			r[B_CHEST].x += (0.22 + 0.05 * nf) * w
			r[B_NECK].x -= 0.35 * w
			r[B_HEAD].x -= 0.3 * w
			for T in [B_THIGH_L, B_THIGH_R]:
				var s := 1.0 if T == B_THIGH_L else -1.0
				r[T] = r[T].lerp(Vector3(-0.5, s * 0.1, s * 0.16), dur)
				r[T + 1] = r[T + 1].lerp(Vector3(0.62, 0, 0), dur)
			var gg := _gogus_ters(r)
			for sol in [true, false]:
				var T := B_THIGH_L if sol else B_THIGH_R
				var s := 1.0 if sol else -1.0
				var diz: Vector3 = (BONE_OFS[T] as Vector3) + Basis.from_euler(r[T]) * Vector3(s * 0.03, -0.29, 0.128)
				_el_to(r, sol, gg * diz, Vector3(s, 0.0, -0.5), w)
				var bc := gg.basis * Basis.from_euler(r[T])
				_el_yon(r, sol, bc * Vector3(-s * 0.45, -1.0, 0.1), bc * Vector3(-s * 0.1, 0.0, -1.0), w)
		J_ARKADA:
			_agirlik(r, yan * 0.3, dur)
			for sol in [true, false]:
				var s := 1.0 if sol else -1.0
				_el_to(r, sol, Vector3(s * 0.045, -0.27 - (0.03 if sol else 0.0), -0.165), Vector3(s, 0.0, -0.45), w, Vector3(0.0, s * -0.6, s * 0.3))
			r[B_CHEST].x -= 0.06 * w
		J_ESNE:
			_agirlik(r, yan * 0.4, dur)
			var sol := yan > 0.0                               # çekilen kol
			_el_to(r, sol, Vector3(-yan * 0.30, 0.10, 0.18), Vector3(yan * 0.3, -0.4, 1.0), w)
			_el_to(r, not sol, Vector3(yan * 0.02, 0.10, 0.30), Vector3(-yan, -0.5, 0.4), w, Vector3(0.0, 0.0, yan * 0.5))
			r[B_CHEST].y += -yan * (0.22 + 0.06 * sin(tt * 1.1)) * w
			r[B_HEAD].y += yan * 0.25 * w
		J_ARMA:
			_agirlik(r, 0.4, dur)
			_el_to(r, false, Vector3(0.0, -0.010 + 0.004 * nf, 0.188), Vector3(-0.75, -1.0, -0.1), w)
			_el_yon(r, false, Vector3(1.0, 0.45, -0.02), Vector3(0.0, 0.0, -1.0), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(0.0, 0.0, 0.13), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.28, 0, 0), w)
			r[B_CHEST].x -= 0.05 * w
			r[B_HEAD].x -= 0.08 * w
		J_ISTE_R, J_ISTE_L:
			var U := B_UARM_R if n == J_ISTE_R else B_UARM_L
			var s := -1.0 if n == J_ISTE_R else 1.0
			r[U] = Quaternion.from_euler(r[U]).slerp(Quaternion.from_euler(Vector3(-2.72 + 0.1 * sin(tt * 7.0), 0.0, s * 0.28)), w).get_euler()
			r[U + 1] = r[U + 1].lerp(Vector3(-0.22, 0, 0), w)
		J_GOSTER_R, J_GOSTER_L:
			var U := B_UARM_R if n == J_GOSTER_R else B_UARM_L
			var s := -1.0 if n == J_GOSTER_R else 1.0
			r[U] = Quaternion.from_euler(r[U]).slerp(Quaternion.from_euler(Vector3(-1.32 + 0.07 * sin(tt * 5.0), 0.0, s * 0.55)), w).get_euler()
			r[U + 1] = r[U + 1].lerp(Vector3(-0.12, 0, 0), w)
			r[B_CHEST].y += s * 0.12 * w
			r[B_HEAD].y += s * 0.3 * w
		J_ALKIS:
			var c := absf(sin(tt * 8.5))
			for sol in [true, false]:
				var s := 1.0 if sol else -1.0
				_el_to(r, sol, Vector3(s * (0.035 + 0.075 * c), -0.02, 0.33), Vector3(s, -0.9, 0.0), w)
				_el_yon(r, sol, Vector3(-s * 0.12, 0.45, 1.0), Vector3(-s, 0.0, 0.0), w)
		J_TER:
			_agirlik(r, yan * 0.5, dur)
			var sol := yan > 0.0
			_el_to(r, sol, Vector3(-yan * (0.075 - 0.05 * sin(tt * 1.8)), 0.42, 0.175), Vector3(yan, 0.15, 0.35), w, Vector3(0, 0, 0))
			r[B_HEAD] += Vector3(0.24, yan * 0.1, 0.0) * w
		J_RAHAT:
			_agirlik(r, yan * 0.85, dur)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(0.03 + 0.02 * nf, 0.0, 0.15), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.05 - 0.02 * nf, 0.0, -0.13), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.3, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.42, 0, 0), w)
		J_FORMA:
			_agirlik(r, yan * 0.5, dur)
			for sol in [true, false]:
				var s := 1.0 if sol else -1.0
				_el_to(r, sol, Vector3(s * 0.125, -0.33 - 0.012 * sin(tt * 2.6), 0.155), Vector3(s, 0.0, -0.4), w, Vector3(0.1, s * 0.3, 0.0))
			r[B_HEAD].x += 0.22 * w

## 3.38 Gelen topu yumuşatma: ayak topa uzanıp geri çekilir, uyluk kalkar ya da göğüs geriye açılır (kontrol.x türü söyler)
func _kontrol_pose(r: PackedVector3Array) -> void:
	var q := kontrol.y / 0.42
	var w := smoothstep(0.0, 0.18, q) * (1.0 - smoothstep(0.55, 1.0, q))
	var sag := kontrol.x > 0.0
	var tur := int(absf(kontrol.x) + 0.5)
	var T := B_THIGH_R if sag else B_THIGH_L
	var s := -1.0 if sag else 1.0
	if tur == 1:
		if ball_l.z > 0.0 and ball_l.z < 0.9 and absf(ball_l.x) < 0.5:
			_foot_to(r, sag, Vector3(ball_l.x - s * 0.03, 0.12, minf(ball_l.z, 0.55) - 0.1 - 0.1 * q), w * 0.8, -0.25, s * 0.55)
		else:
			r[T] += Vector3(-0.35, s * 0.4, 0.0) * w
			r[T + 1].x += 0.3 * w
	elif tur == 2:
		r[T] = r[T].lerp(Vector3(-1.25 + 0.35 * q, 0.0, s * 0.08), w)
		r[T + 1] = r[T + 1].lerp(Vector3(1.35, 0, 0), w)
		r[B_SPINE].x -= 0.08 * w
	else:
		r[B_SPINE].x -= 0.28 * w
		r[B_CHEST].x -= 0.16 * w
		r[B_HEAD].x += 0.35 * w
		for K in [B_THIGH_L, B_THIGH_R]:
			r[K].x -= 0.16 * w
			r[K + 1].x += 0.34 * w
	var ac := 0.35 if tur == 1 else 0.7
	r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.25, 0.0, ac), w * 0.8)
	r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.25, 0.0, -ac), w * 0.8)
	r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.7, 0, 0), w * 0.7)
	r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.7, 0, 0), w * 0.7)
	r[B_HEAD].x += 0.15 * w

## 3.31 Çalım pozları: ayak gerçekten topa değer (ball_l), gövde önce aldatma yanına, sonra çıkış yanına yatar.
## s: çalımın gittiği yan (+1 sol = +X). F: aldatan/uzak ayak (−s yanı), N: çıkış yanındaki ayak.
func _skill_pose(r: PackedVector3Array, a: String, k: float, s: float) -> void:
	var w := _env(k, 0.1, 0.18)
	var b := ball_l
	var f_right := s > 0.0                 # −s yanındaki ayak: s=+1 (sola gidiş) → sağ ayak
	var F := B_THIGH_R if f_right else B_THIGH_L
	var N := B_THIGH_L if f_right else B_THIGH_R
	var ank := Vector3(0, 0.0, -0.09)      # ayak bileği topun biraz gerisinde (ayak ucu topa gelir)
	var sway := 0.0                        # + çıkış yanına yatma
	var crouch := 0.55
	var twist := 0.0
	var arms := 0.8
	# destek duruşu: iki diz bükük, ağırlık alçak
	for T in [B_THIGH_L, B_THIGH_R]:
		r[T] = r[T].lerp(Vector3(-0.3, 0.0, 0.07 if T == B_THIGH_L else -0.07), w)
		r[T + 1] = r[T + 1].lerp(Vector3(crouch, 0.0, 0.0), w)
	match a:
		"feint":
			var fk := sin(clampf(k / 0.48, 0.0, 1.0) * PI)
			var out := smoothstep(0.45, 0.62, k)
			sway = -1.0 * fk + 0.75 * out
			twist = -0.55 * fk + 0.4 * out
			# aldatma: −s ayağı yana geniş basar
			_foot_to(r, f_right, Vector3(-s * (0.2 + 0.24 * fk), 0.08, 0.12), w * fk)
			# çıkış: +s ayağının dışı topu iter
			var h := smoothstep(0.38, 0.5, k) * (1.0 - smoothstep(0.72, 0.9, k))
			_foot_to(r, not f_right, b + ank + Vector3(-s * 0.1, 0.0, 0.0), w * h, 0.25, -s * 0.35)
		"stepover", "double":
			var n := 1 if a == "stepover" else 2
			var span := 0.52 if n == 1 else 0.35
			for i in n:
				var q := clampf((k - 0.02 - i * 0.31) / span, 0.0, 1.0)
				var on := sin(q * PI)
				if on <= 0.0:
					continue
				var side_f := s if i == n - 1 else -s         # son makas çıkışın tersine aldatır
				var fr := side_f > 0.0
				var an := q * PI
				# ayak topun iç yanından önüne, oradan dışına dolanır
				var c := b + Vector3(side_f * cos(an) * 0.24, 0.07 + 0.1 * sin(an), sin(an) * 0.2 - 0.08)
				_foot_to(r, fr, c, w * smoothstep(0.0, 0.35, on), -0.1)
				sway += -side_f * s * 0.85 * on
				twist += -side_f * s * 0.35 * on
			var out := smoothstep(0.56 if n == 1 else 0.7, 0.8 if n == 1 else 0.88, k)
			sway += 0.8 * out
			var h := smoothstep(0.52 if n == 1 else 0.66, 0.62 if n == 1 else 0.74, k) * (1.0 - smoothstep(0.84, 0.97, k))
			_foot_to(r, not f_right, b + ank + Vector3(-s * 0.1, 0.0, 0.0), w * h, 0.25, -s * 0.3)
		"ballroll":
			# taban topun üstünde yuvarlanır, öbür ayak yana sekerek açılır
			var on := smoothstep(0.02, 0.12, k) * (1.0 - smoothstep(0.7, 0.86, k))
			_foot_to(r, f_right, b + Vector3(0.0, 0.17, -0.06), w * on, -0.3)
			_foot_to(r, not f_right, Vector3(s * (0.2 + 0.3 * sin(clampf(k / 0.7, 0.0, 1.0) * PI)), 0.08 + 0.05 * sin(clampf(k / 0.35, 0.0, 1.0) * PI), 0.0), w * on * 0.8)
			sway = 0.55 * sin(k * PI)
			twist = 0.25
		"skill":
			var h1 := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.26, 0.4, k))
			_foot_to(r, f_right, b + Vector3(-s * 0.13, 0.0, -0.05), w * h1, 0.0, s * 0.5)
			var h2 := smoothstep(0.28, 0.4, k) * (1.0 - smoothstep(0.8, 0.96, k))
			_foot_to(r, not f_right, b + Vector3(s * 0.05, 0.0, -0.14), w * h2, 0.15, -s * 0.4)
			sway = -0.45 * h1 + 0.8 * smoothstep(0.3, 0.6, k)
			twist = 0.35 * sin(k * PI)
		"roulette":
			var spin := smoothstep(0.12, 0.9, k)
			r[B_ROOT].y += -s * TAU * spin
			var inv := Basis(Vector3.UP, s * TAU * spin)       # gövde dönerken top dünyada kalır
			var bb := inv * b
			var h1 := smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.34, 0.44, k))
			_foot_to(r, not f_right, Basis(Vector3.UP, -s * TAU * spin) * (bb + Vector3(0, 0.17, -0.05)), w * h1, -0.3)
			var h2 := smoothstep(0.42, 0.54, k) * (1.0 - smoothstep(0.74, 0.88, k))
			_foot_to(r, f_right, Basis(Vector3.UP, -s * TAU * spin) * (bb + Vector3(0, 0.17, -0.05)), w * h2, -0.3)
			arms = 1.15
			sway = 0.25 * sin(k * PI)
		"elastico":
			# aynı ayak: dışıyla dışarı, bileğin dönüşüyle içiyle içeri
			var h := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.76, 0.92, k))
			var inn := smoothstep(0.36, 0.5, k)
			_foot_to(r, f_right, b + Vector3(lerpf(s * 0.11, -s * 0.13, inn), 0.01, -0.08), w * h, 0.15, lerpf(-s * 0.4, s * 0.7, inn))
			sway = -0.85 * sin(clampf(k / 0.46, 0.0, 1.0) * PI) + 0.85 * smoothstep(0.46, 0.66, k)
			twist = -0.3 * sin(clampf(k / 0.46, 0.0, 1.0) * PI) + 0.35 * smoothstep(0.46, 0.66, k)
		"drag":
			var h := smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.5, 0.66, k))
			_foot_to(r, f_right, b + Vector3(0.0, 0.17, -0.05), w * h, -0.35)
			r[B_SPINE].x -= 0.18 * h * w
			twist = 0.6 * smoothstep(0.3, 0.6, k) * (1.0 - smoothstep(0.7, 1.0, k))
			sway = 0.35 * sin(k * PI)
		"cruyff":
			# vuracakmış gibi açılır, ayağın içiyle topu destek bacağının arkasından geçirir
			var fake := sin(clampf(k / 0.28, 0.0, 1.0) * PI)
			var h := smoothstep(0.2, 0.3, k) * (1.0 - smoothstep(0.56, 0.72, k))
			r[F] = r[F].lerp(Vector3(0.75, 0.0, -s * 0.15), fake * w)
			r[F + 1] = r[F + 1].lerp(Vector3(1.2, 0.0, 0.0), fake * w)
			_foot_to(r, f_right, b + Vector3(-s * 0.1, 0.02, 0.1), w * h, 0.2, s * 0.9)
			twist = -0.4 * fake + 0.6 * smoothstep(0.35, 0.65, k)
			sway = 0.5 * smoothstep(0.3, 0.6, k)
		"rainbow":
			# top iki ayak arasında topukla yukarı: gövde öne eğilir, bacaklar geriden kalkar
			var pin := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.24, 0.34, k))
			_foot_to(r, f_right, b + Vector3(0.0, 0.0, 0.12), w * pin)
			_foot_to(r, not f_right, b + Vector3(0.0, 0.0, -0.16), w * pin)
			var fl := smoothstep(0.2, 0.34, k) * (1.0 - smoothstep(0.42, 0.58, k))
			r[F] = r[F].lerp(Vector3(0.7, 0.0, 0.0), fl * w)
			r[F + 1] = r[F + 1].lerp(Vector3(1.7, 0.0, 0.0), fl * w)
			r[B_SPINE].x += 0.42 * fl * w
			r[B_HEAD].x -= 0.75 * smoothstep(0.34, 0.5, k) * (1.0 - smoothstep(0.7, 0.92, k)) * w
			arms = 1.1
	r[B_ROOT].z += -s * 0.2 * sway * w
	r[B_ROOT].x += 0.07 * w
	r[B_HIPS].z += s * 0.1 * sway * w
	r[B_SPINE] = r[B_SPINE].lerp(Vector3(r[B_SPINE].x * 0.5 + 0.2, s * twist * 0.45, -s * 0.14 * sway), w)
	r[B_CHEST].y += s * twist * 0.45 * w
	if a != "rainbow":
		r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.24, -s * twist * 0.5, s * 0.12 * sway), w)
	r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.25 - 0.3 * s * twist, 0.0, arms - 0.25 * s * sway), w)
	r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.25 + 0.3 * s * twist, 0.0, -arms - 0.25 * s * sway), w)
	r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.75, 0.0, 0.0), w)
	r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.75, 0.0, 0.0), w)

## 3.31 Top saklama: alçak ve geniş duruş, gövde rakibe yan, taban topta, rakip yanındaki kol açık
func _shield_pose(r: PackedVector3Array, w: float) -> void:
	var b := ball_l
	var right := b.x < 0.0
	for T in [B_THIGH_L, B_THIGH_R]:
		r[T] = r[T].lerp(Vector3(-0.42, 0.0, 0.16 if T == B_THIGH_L else -0.16), w)
		r[T + 1] = r[T + 1].lerp(Vector3(0.78, 0.0, 0.0), w)
	_foot_to(r, right, b + Vector3(0.0, 0.17, -0.05), w * 0.95, -0.3)
	r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.3, 0.0, 0.0), w)
	r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.12, 0.5 if right else -0.5, 0.0), w)
	r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.35 if right else 0.1, 0.0, 1.05), w)
	r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(0.1 if right else -0.35, 0.0, -1.05), w)
	r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.55, 0.0, 0.0), w)
	r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.55, 0.0, 0.0), w)

## 3.36 Omuz omuza: gövde rakibe yaslanır, rakip tarafındaki kol ona dayanır, öbür kol denge için açılır, dizler kırılır.
func _omuz_pose(r: PackedVector3Array) -> void:
	var w := minf(omuz.length(), 1.0)
	var yn := clampf(omuz.x, -1.0, 1.0)
	var on := clampf(omuz.y, -1.0, 1.0)
	r[B_ROOT].z -= 0.24 * yn
	r[B_ROOT].x += 0.14 * on
	r[B_SPINE] += Vector3(0.16 * w, 0.0, -0.1 * yn)
	r[B_HEAD].x -= 0.1 * w
	for T in [B_THIGH_L, B_THIGH_R]:
		r[T].x -= 0.16 * w
		r[T].z += (0.09 if T == B_THIGH_L else -0.09) * w
		r[T + 1].x += 0.3 * w
	# yakın kol: dirsek kırık, önkol rakibin gövdesinde; uzak kol: açık
	var sol := yn >= 0.0
	var yak := B_UARM_L if sol else B_UARM_R
	var uzk := B_UARM_R if sol else B_UARM_L
	var ys := 1.0 if sol else -1.0
	r[yak] = r[yak].lerp(Vector3(-0.35 - 0.3 * maxf(on, 0.0) + 0.5 * maxf(-on, 0.0), 0.0, 0.72 * ys), w * 0.9)
	r[yak + 1] = r[yak + 1].lerp(Vector3(-1.0, 0.0, 0.0), w * 0.9)
	r[uzk] = r[uzk].lerp(Vector3(r[uzk].x * 0.6 - 0.1, 0.0, -0.95 * ys), w * 0.75)
	r[uzk + 1] = r[uzk + 1].lerp(Vector3(-0.6, 0.0, 0.0), w * 0.75)

## 3.8 Koşuda ayak kilidi: kayıttaki (CMU) koşuda ayak yarım devir yerde kalıyor ve geriye yavaş süpürüyordu; hızlı koşuda
## ayak yerde kayıyordu. Basış penceresi hızla kısalır; pencerede bacak kalçadan döndürülerek ayak bileği yere göre sabit
## tutulur (kalçanın altından hız × süre kadar geriye süpürür); pencere dışında diz bükülüp ayak yerden kaldırılır.
func _plant_legs(r: PackedVector3Array, ph: float, spd: float, w: float) -> void:
	var ks := smoothstep(2.4, 3.8, spd) * w
	if ks <= 0.01:
		return
	var rate := 4.6 + 0.75 * spd
	var hw := minf(1.05, 0.42 * rate / spd)          # basış yarı genişliği (evre, radyan): süpürme en çok ~0.84 m
	var ab := r[B_ROOT].x + r[B_HIPS].x
	for leg in 2:
		var T := B_THIGH_L if leg == 0 else B_THIGH_R
		var c := 3.4 + (0.0 if leg == 0 else PI)
		var d := wrapf(ph - c, -PI, PI)
		var ad := absf(d)
		var lock := 1.0 - smoothstep(hw, hw + 0.22, ad)
		var u := clampf(d / hw, -1.0, 1.0)
		# kalça basışın ortasında en alçak (diz esner), uçlarda yükselir
		plant_base[leg] = -0.075 + 0.04 * u * u
		if lock > 0.0:
			# iki kemikli ters kinematik: ayak bileği yerde, kalçanın altından hız × süre kadar geriye süpürür
			var cz := cos(r[T].z + r[B_HIPS].z + r[B_ROOT].z)
			var back := 0.03 + spd * clampf(d, -hw - 0.22, hw + 0.22) / rate
			var down: float = (LEG + plant_base[leg]) / maxf(cz, 0.5)
			var L := clampf(sqrt(back * back + down * down), 0.2, L_THIGH + L_SHIN - 0.004)
			var ck := clampf((L_THIGH * L_THIGH + L_SHIN * L_SHIN - L * L) / (2.0 * L_THIGH * L_SHIN), -1.0, 1.0)
			var kn := PI - acos(ck)
			var th := atan2(back, down) - asin(clampf(L_SHIN * sin(kn) / L, -1.0, 1.0))
			var k := lock * ks
			r[T].x = lerpf(r[T].x, th - ab, k)
			r[T + 1].x = lerpf(r[T + 1].x, kn, k)
		# pencere dışında ayak yerden kalkar (kayıtta yerde kalan geç salınım ve itiş evreleri)
		var lift := smoothstep(hw, hw + 0.35, ad) * (1.0 - smoothstep(1.7, 2.4, ad))
		r[T + 1].x += 0.55 * lift * ks
		plant[leg] = lock * ks
	plant_on = true

## Vuruş: k 0..1, right: sağ ayak, power: güç, loft: havalı, low: yerden sert.
func _kick(r: PackedVector3Array, k: float, right: bool, power: float, loft: float, low: float, inside := 0.0) -> void:
	# Gerçek vuruş biyomekaniği: (kurulma) → topa temas k≈0.1 → bacak takibi yükselir → iniş. Top t=0'da çıkar;
	# insan vuruşunda bacak kurulumu basılı tutarken (windup) yapılmıştır, bu yüzden temas hemen olur.
	var T := B_THIGH_R if right else B_THIGH_L
	var P := B_THIGH_L if right else B_THIGH_R
	var arm_o := B_UARM_L if right else B_UARM_R
	var arm_s := B_UARM_R if right else B_UARM_L
	var sd := -1.0 if right else 1.0
	var c := 0.1
	var pk := 0.42
	var w0 := maxf(clampf(kick_wu * 2.0, 0.0, 1.0), smoothstep(0.0, 0.06, k))
	var w := w0 * (1.0 - smoothstep(0.7, 1.0, k))
	var bk := clampf(kick_wu, 0.35, 1.0)
	# kurulma pozu (geriye çekilmiş bacak) ve takip tepe pozu
	var b_th := (0.5 + 0.45 * power) * bk
	var b_kn := (1.35 + 0.35 * power) * bk
	var f_th := -(0.9 + 0.7 * power + 0.5 * loft) * (1.0 - 0.1 * inside)
	var th: float
	var kn: float
	var ft: float
	if k < c:
		var q := k / c
		th = lerpf(b_th, -0.12 - 0.1 * power, q * q)
		kn = lerpf(b_kn, 0.3, q)
		ft = lerpf(-0.2, 0.35 + 0.35 * power * (1.0 - inside), q)
	elif k < pk:
		var q := (k - c) / (pk - c)
		var e := 1.0 - (1.0 - q) * (1.0 - q)
		th = lerpf(-0.12 - 0.1 * power, f_th, e)
		kn = lerpf(0.3, 0.08 + 0.25 * inside, e)
		ft = 0.35 + 0.35 * power * (1.0 - inside)
	else:
		var q := (k - pk) / (1.0 - pk)
		var e := q * q * (3.0 - 2.0 * q)
		th = lerpf(f_th, 0.05, e)
		kn = lerpf(0.08 + 0.25 * inside, 0.55 * (1.0 - e) + 0.1, e)
		ft = lerpf(0.35 + 0.35 * power * (1.0 - inside), 0.0, e)
	var swing := sin(clampf(k / pk, 0.0, 1.0) * PI)
	# iç ayak: diz dışa, ayak ucu dışa açılır, bacak gövdenin önünden çapraz geçer
	r[T] = r[T].lerp(Vector3(th, sd * 0.45 * inside * swing, -sd * (0.06 + 0.12 * inside) + sd * 0.1 * power * swing), w)
	r[T + 1] = r[T + 1].lerp(Vector3(kn, 0.0, 0.0), w)
	r[T + 2] = r[T + 2].lerp(Vector3(ft, sd * 0.9 * inside, 0.0), w)
	# destek bacağı: topun yanına basar, diz bükük, gövde ağırlığını taşır
	var pl := 1.0 - smoothstep(0.55, 0.9, k)
	r[P] = r[P].lerp(Vector3(-0.28 * pl, 0.0, sd * 0.06 * pl), w)
	r[P + 1] = r[P + 1].lerp(Vector3(0.25 + 0.3 * pl * (0.6 + 0.4 * power), 0.0, 0.0), w)
	r[P + 2] = r[P + 2].lerp(Vector3(0.0, 0.0, 0.0), w)
	# gövde: kurulmada vuran tarafa doğru açılır, vuruşta karşıya döner; alçak vuruşta öne, havalıda geriye eğilir
	var tw := lerpf(-1.0, 1.0, smoothstep(0.0, pk, k)) if kick_wu > 0.05 or k > 0.02 else 0.0
	var lean := (0.12 + 0.22 * low - 0.3 * loft) * swing + 0.04
	r[B_HIPS] = r[B_HIPS].lerp(Vector3(0.0, sd * 0.22 * power * tw, -sd * 0.08 * swing), w)
	r[B_SPINE] = r[B_SPINE].lerp(Vector3(lean, sd * 0.12 * tw, sd * 0.1 * swing), w)
	r[B_CHEST] = r[B_CHEST].lerp(Vector3(lean * 0.6, sd * (0.18 + 0.2 * power) * tw, sd * 0.06), w)
	# kollar: karşı kol dengede yana-yukarı açılır, vuran taraf kolu geride
	r[arm_o] = r[arm_o].lerp(Vector3(-0.3 - 0.35 * power * swing, 0.0, -sd * (0.75 + 0.55 * power) * (0.55 + 0.45 * swing)), w)
	r[arm_o + 1] = r[arm_o + 1].lerp(Vector3(-0.5, 0.0, 0.0), w)
	r[arm_s] = r[arm_s].lerp(Vector3(0.35 + 0.35 * power * swing, 0.0, sd * (0.3 + 0.25 * power)), w)
	r[arm_s + 1] = r[arm_s + 1].lerp(Vector3(-0.35, 0.0, 0.0), w)
	# baş topa bakar, takipte kalkar
	r[B_NECK] = r[B_NECK].lerp(Vector3(0.1, 0.0, 0.0), w)
	r[B_HEAD] = r[B_HEAD].lerp(Vector3(lerpf(0.45, 0.1, smoothstep(c, 0.7, k)) * (1.0 - loft * 0.5), 0.0, 0.0), w)

## Basılı tutarken bacağı kurar (wu 0..1): vuruş anında temas hemen olur.
func _windup(r: PackedVector3Array, wu: float, right: bool, power: float, inside: float) -> void:
	var T := B_THIGH_R if right else B_THIGH_L
	var P := B_THIGH_L if right else B_THIGH_R
	var arm_o := B_UARM_L if right else B_UARM_R
	var arm_s := B_UARM_R if right else B_UARM_L
	var sd := -1.0 if right else 1.0
	var w := smoothstep(0.0, 1.0, minf(1.0, wu * 2.0))
	var bk := clampf(wu, 0.35, 1.0)
	r[T] = r[T].lerp(Vector3((0.5 + 0.45 * power) * bk, 0.0, -sd * (0.06 + 0.12 * inside)), w)
	r[T + 1] = r[T + 1].lerp(Vector3((1.35 + 0.35 * power) * bk, 0.0, 0.0), w)
	r[T + 2] = r[T + 2].lerp(Vector3(-0.2, sd * 0.6 * inside, 0.0), w)
	r[P] = r[P].lerp(Vector3(-0.28, 0.0, sd * 0.06), w)
	r[P + 1] = r[P + 1].lerp(Vector3(0.4 + 0.15 * power, 0.0, 0.0), w)
	r[P + 2] = r[P + 2].lerp(Vector3.ZERO, w)
	r[B_HIPS] = r[B_HIPS].lerp(Vector3(0.0, -sd * 0.22 * power, 0.0), w)
	r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.06, -sd * 0.12, 0.0), w)
	r[B_CHEST] = r[B_CHEST].lerp(Vector3(0.03, -sd * (0.18 + 0.2 * power), 0.0), w)
	r[arm_o] = r[arm_o].lerp(Vector3(-0.3, 0.0, -sd * (0.55 + 0.4 * power)), w)
	r[arm_o + 1] = r[arm_o + 1].lerp(Vector3(-0.5, 0.0, 0.0), w)
	r[arm_s] = r[arm_s].lerp(Vector3(-0.1, 0.0, sd * 0.35), w)
	r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.45, 0.0, 0.0), w)
