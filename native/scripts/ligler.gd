class_name Ligler
## DERBİ: yalnız özgün kulüpler; 97 sürümünde gerçek takım tabloları dağıtılmaz.
const GERCEK := false

static var ligler: Array = []      # {ulke, ad, takimlar: [takım sırası]}
static var ulkeler: Array = []     # {kod, ad, bayrak, ligler: [lig sırası]}
static var _sira := {}             # Özgün takım anahtarı -> takım sırası

static func kur(uydurma: Array) -> Array:
	ligler = []
	ulkeler = []
	_sira = {}
	var out := uydurma.duplicate()
	# Oyunun uydurma kulüpleri en sonda kendi ligi olarak durur
	var son := {"ulke": ulkeler.size(), "ad": "DERBİ Ligi", "takimlar": []}
	for i in uydurma.size():
		var t: Dictionary = out[i]
		t["anahtar"] = "DRB/" + str(t.name)
		t["lig"] = ligler.size()
		t["ulke"] = ulkeler.size()
		_sira[t.anahtar] = i
		(son.takimlar as Array).append(i)
	ulkeler.append({"kod": "DRB", "ad": "DERBİ", "bayrak": "s:DRB", "ligler": [ligler.size()]})
	ligler.append(son)
	return out

static func lig_of(ti: int) -> Dictionary:
	return ligler[int(Teams.list()[ti].lig)]

static func lig_adi(ti: int) -> String:
	var l := lig_of(ti)
	var u: Dictionary = ulkeler[int(l.ulke)]
	return str(l.ad) if u.kod == "DRB" else "%s  •  %s" % [u.ad, l.ad]

static func anahtar(ti: int) -> String:
	return str(Teams.list()[ti].anahtar)

## Kayıtlı anahtarın bugünkü sırası; kulüp artık listede yoksa -1.
static func bul(key: String) -> int:
	Teams.list()
	return int(_sira.get(key, -1))

## Aynı ligin içinde d kadar ilerler.
static func kaydir(ti: int, d: int) -> int:
	var l: Array = lig_of(ti).takimlar
	return int(l[posmod(l.find(ti) + d, l.size())])

## İlk açılışta seçili gelen iki takım.
static func varsayilan() -> Array:
	return [0, 1]

static func ad_havuzu(_kod: String) -> Array:
	return [Teams.FIRST, Teams.LAST]
