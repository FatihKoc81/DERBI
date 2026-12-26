# Oyuncu ağları (2.8.0)

`native/assets/players/` bu betiklerle üretilir. Kaynak: npm paketi `ara3d-data@1.3.0` (CC0-1.0): MakeHuman tabanlı
temel ağ, biçim hedefleri, iskelet, vücut/saç/kaş/kirpik/göz/ayakkabı vekilleri ve deri dokuları
(Data Collection AB, Joel Palmius, Jonas Hauquier; CC0). Paketin kodu çalıştırılmaz, yalnız veri dosyaları okunur.

```
npm pack ara3d-data@1.3.0 && mkdir ara3d-data && tar xzf ara3d-data-1.3.0.tgz -C ara3d-data
MH_ASSETS=ara3d-data/package/assets python3 tools/players/export.py /tmp/pm
SRC=/tmp/pm godot --headless --path native --script res://scripts/_import_players.gd
```

- `mh.py`: hedefleri çözer (idx ve değerler delta kodlu), atletik genç erkek gövdesi kurar.
- `convert.py`: vekil uydurma, MH kemik ağırlıklarını oyunun 18 kemiğine toplar, A-pozdan oyunun dinlenme pozuna (kollar aşağı) taşır.
- `export.py`: 6 yüz/vücut varyantı × LOD 0/1 + 5 saç; forma bölgesi için dinlenme konumu (CUSTOM0) ve kol/kafa/bacak ağırlığı (COLOR).
  Godot saat yönündeki üçgeni ön yüz sayar; dizinler ters çevrilir.
- Dokular `native/assets/players/tex/` (deri 1024², saç 512² LA).

## 3.31.0: ikinci adım (forma, saç, kapanma)

`export.py` çıktısı (ya da depodaki eski ağlar) `kit.py` ile oyundaki son hale gelir: bol forma ve şort, kol ağzı/paça/yaka astarı,
katmanlı kısa saç (`crop_V_L`), köşe başına ortam kapanması, kumaşın diz/dirsek altına bağlanmaması. Dış veri gerekmez.
**Not:** `kit.py` 3.30 ağlarını bekler; onları 8bce6e7 sürümünden (`git show 8bce6e7:native/assets/players/...`) alıp `_dump_players.gd` ile .bin'e çevir.

```
OUT=/tmp/mesh godot --headless --path native --script res://scripts/_dump_players.gd    # .res → .bin (eski ağlarla)
g++ -O3 -march=native -fopenmp tools/players/ao.cpp -o /tmp/ao
python3 tools/players/kit.py /tmp/mesh /tmp/mout /tmp/ao                                 # V=2 tek varyant
SRC=/tmp/mout godot --headless --path native --script res://scripts/_import_players.gd
```

`textures.py`: `cloth.png` (kumaş/gözenek), `strand.png` (saç teli), `glyphs.png` (forma arkası harfleri; yazı tipi açık lisanslı).

## 3.32.0: yüzler ve saç (`yuz/`)

Altı gövdenin kafası ortak topolojide; ortalamaları "ortak kafa"dır (`canon.py`). Her kafa bundan biçimlenir, dokular ortak kafanın açılımına
çizildiği için göz, dudak, kaş ve sakal bütün kafalarda aynı doku yerine düşer. Kafalar uydurmadır; gerçek kişi örnek alınmaz.

```
export MOUT=/tmp/mout                                  # kit.py çıktısı
python3 tools/players/yuz/boya.py                      # yuz_a.png, yuz_b.png, kas.png
python3 tools/players/yuz/kafa.py /tmp/mout2           # body_V_0 (kafasız) + kafa_0..14
python3 tools/players/yuz/sac.py /tmp/mout2            # sac_B_L, kabuk_L, tutam.png
SRC=/tmp/mout2 godot --headless --path native --script res://scripts/_import_players.gd
```

- `bas.py`: `HEADS` listesi (mm ölçüleriyle kafa biçimleri); `clay.py`: boyasız ön izleme.
- Boyun halkası bütün kafalarda ve gövdelerde birebir aynı köşelerdir (`HK`, `RW`): dikişte aralık olmaz.
- Dört dokunun `.import` ayarı: VRAM sıkıştırma + yüksek kalite, mipmap, detect_3d kapalı.
- Kontrol: `_portre.gd` (SHOT_DIR, TAKIM, BAS, YAW, TERS, TOD, EXPR, UZAK).

## 3.38.0: insan ölçüsü ve kumaş

Son adım depodaki ağların üstünde çalışır (3.37.0'daki `body_V_0/1.res`; 3.38'inkine ikinci kez uygulanmaz):

```
git show 826174c:native/assets/players/body_0_0.res > ...   # altı gövde, iki ayrıntı
OUT=/tmp/m37 godot --headless --path native --script res://scripts/_dump_players.gd      # 3.37.0 ağlarıyla
MOUT=/tmp/mout python3 tools/players/yuz/kafa.py /tmp/m38 && rm /tmp/m38/body_*          # kafalar (boyun() ile)
python3 tools/players/beden.py /tmp/m37 /tmp/m38                                         # gövdeler + yaka bandı
SRC=/tmp/m38 godot --headless --path native --script res://scripts/_import_players.gd
godot --headless --path native --script res://scripts/_lod_uret.gd                       # yayın uzaklığı
python3 tools/players/kumas.py native/assets/players/tex                                 # kıvrımlar
```

## 3.39.0: fotoğraf ten ve eller

```
MOUT=/tmp/mout python3 tools/players/yuz/boya.py native/assets/players/tex               # yuz_a, yuz_b, yuz_d, kil, kas
MOUT=/tmp/mout python3 tools/players/yuz/sac.py /tmp/m39
python3 tools/players/beden.py /tmp/m37 /tmp/m39 && python3 tools/players/el.py /tmp/m39      # el.py ikinci kez uygulanmaz
SRC=/tmp/m39 godot --headless --path native --script res://scripts/_import_players.gd && godot --headless --path native --script res://scripts/_lod_uret.gd
```
