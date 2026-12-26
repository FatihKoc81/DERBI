# CLAUDE.md

## Proje (2026-12-05)
- Ürün: `native/` Godot 4.5.1 (3.28.0 öncesi 4.3) yerel 3D futbol, yalnız Android telefon (yatay). `android/` eski WebView, geliştirilmez.
- Betikler: `game_state.gd` (autoload, ayarlar/rekor/giriş haritası, kol device -1, kariyer `user://derbi_kariyer.cfg`: lig/kupa/kupa vitrini, `on_match_finished`), `ligler.gd` (ülke/lig/kulüp verisi, bayrak, ad havuzları), `teams.gd` (16 kurgusal kulüp + gerçek ligler, 6 diziliş, `match_kit` forma çakışması/üçüncü forma), `competition.gd` (lig fikstürü, Poisson simülasyon, puan tablosu, gol krallığı, 16'lı kupa + uzatma/penaltı), `footballer.gd`, `player_model.gd` (prosedürel iskelet), `ball.gd` (özel fizik), `match.gd` (AI, kurallar, kaleci, tekrar, kamera, `match_kind` friendly/league/cup/penalties, `human_side` ile deplasman insanı), `match_hud.gd` (yayın HUD, sesli yorum `DisplayServer.tts_*`, `project.godot` audio/general/text_to_speech=true), `stadium.gd`, `sfx.gd`, `main_menu.gd` (sayfalar: main/teams/league/cup/tactics/settings).
- Doğrulama: `godot --headless --fixed-fps 60 --path native --script res://scripts/validate.gd` (menü sayfaları, lig/kupa mantığı, kariyer sonucu, tam CPU maçı, penaltı modu, deplasman insanı, kol). CI `godot-android.yml` APK'yı `derbi-android-latest` sürümüne koyar. `VERSION_CODE` = export_presets `version/code`.
- Ekran görüntüsü araçları (dışa aktarılmaz): `scripts/_tv_shot.gd`, `scripts/_menu_shot.gd`, `_flow_shot.gd`, `_stadium_shot.gd`, `_feature_shot.gd`, `_model_shot.gd` (`SHOT_DIR=... xvfb-run godot --rendering-driver vulkan --path native --script res://scripts/<araç>.gd`).
- 3.37'den beri (sahip 2026-12-25: "gerçek takımlar olsun") kulüp adları ve renkleri gerçek; arma, sponsor, forma markası ve futbolcu adı GERÇEK OLMAZ (bizim çizim, uydurma ad). Tek kaynak `ligler.gd`; `Ligler.GERCEK = false` yalnız 16 uydurma kulübü bırakır (Play sürümü kararı sahibin).
- 2.0.0 (sahip 2026-12-11: "PS5 eFootball/FIFA tarzı olsun", logo görseli verdi): logo `branding/derbi_logo_source.png` (APK dışında) →
  `assets/logo.png` (menü sol üst), `icon.png`, uyarlanabilir `icon_fg/bg.png`. Ana sayfa konsol tarzı karolar (`_tile`, `_tile_art`:
  HIZLI MAÇ büyük karo + LİG/KUPA/PENALTILAR/VİTRİN + TAKTİK/AYARLAR/ÇIKIŞ, sağ üst kariyer çipleri). Yeni sayfa `plan` (MAÇ ÖNCESİ:
  iki ilk 11, mevki + kart renkli genel puan, HÜCUM/ORTA SAHA/SAVUNMA karşılaştırması); HIZLI MAÇ → takımlar → plan → BAŞLAT.
  Varsayılan kamera `DİNAMİK GENİŞ` (cam_mode 0, ana tribünden dönerek izler, fov 25-30; eski kayıtlar bir kez geçer, `kamera2`).
  ACES ton eşleme, daha doğal çim. HUD: kontrol edilen oyuncunun başında ad + kondisyon + şut gücü (`MatchHud._update_tag`).
- 2.0.1 (sahip: "gamepad çalışmıyor"): Godot'nun varsayılan ui_* eylemleri yalnız kol 0'ı dinliyor ve ui_accept'te A yoktu → menüler,
  duraklat ve sonuç ekranı kola tepkisizdi. `_setup_input` ui_accept/select/cancel/yön eylemlerini device -1 ile yeniden bağlar
  (A kabul, B geri; plan sayfasında B → takımlar). Ana sayfa karolarına açık odak komşuları. validate: `MENU PAD OK` (device 3).
- 2.0.2 (sahip 2026-12-13): kol düzeni A pas, X şut + savunmada kayarak müdahale, B orta/kafa, Y ara pas. Savunmada A+X birlikte:
  `full_press` (topa/top sahibine son sürat + ek ivme, 1.8 m'de ayak uzatır); X tek başına 0.1 s bekler (`slide_wait`), A gelirse
  kayma iptal. "Oyuncular toptan uzaklaşıyor": `formation_pos` artık topa göre savunma çizgisi (`def_line`) + savunmada hat sıkıştırma
  + güçlü yanal kayma; sahipsiz topa ikinci adam (`chasers2`), savunmada topa 16 m içindekiler alanı daraltır. Ölçüm (CPU maçı):
  topa en yakın 3 oyuncu ort. 11.1 → 7.7 m, takım merkezi 22 → 15.5 m. validate: `PAD LAYOUT OK`, `FULL PRESS OK`, `SLIDE X OK`.
- 2.0.3 (sahip 2026-12-13: "Ayarlara güncelleme koy, APEX'teki gibi"): `updater.gd` (F-SPEED updater'ından): AYARLAR sağ sütunda
  GÜNCELLEMELERİ DENETLE + SÜRÜM. GitHub releases → gövdede `versionCode=N` > `VERSION_CODE` ve .apk varsa APEX kartı (lacivert #0B1528,
  mavi #2F7BE5 çerçeve, İNDİR VE KUR / ŞİMDİ DEĞİL), oyun içi indirme %+çubuk, `OS.shell_open` ile kurulum (FileProvider). Dışa aktarımda
  internet + REQUEST_INSTALL_PACKAGES. Kart açıkken B kartı kapatır, menüde geri sayılmaz (`is_open` 2 kare). validate: `UPDATER OK`.
- 2.1.0 (sahip 2026-12-13 "devam et", önceki: "çok kötü"): DİNAMİK GENİŞ kamera yaklaştı (tribün kenarı HZ+9, yükseklik 15.5, fov 20-24.5;
  oyuncular ekranda ~2 kat büyük). Oyuncu modeli daha atletik (geniş göğüs/omuz, kalın kol, uyluk ve baldır kası, kalın boyun);
  `player.gdshader`: kumaş örgüsü + bel/koltuk altı/şort kıvrımları (normal bozma), sahte ortam kapanması, ten için BACKLIGHT.
  Çimde kuru zemin parlaması azaltıldı (SPECULAR 0.07). Top sahibinin 3B adı küçüldü. validate kayma testi `switch_cd` ile sabitlendi
  (otomatik değişim yüzünden ara sıra kırılıyordu).
- 2.1.1 (sahip 2026-12-13: "oyuncu topa yeterince koşmuyor; pas+şut birlikte faulsüz top alsın; şut kayarak, orta kaymadan müdahale"):
  savunma düzeni A baskı (artık tek A müdahale yapmaz), A+X `full_press` + `_try_tackle(p, false, clean=true)` (başarısızlıkta faul
  yok, 0.25 s sendeleme, 2.2 m menzil, +%6 şans), X kayarak, B (lob) ayakta müdahale (top havadaysa kafa). Koşu: depar dışı hız 0.82 → 0.9,
  tam baskı ×1.12 + 15 m/s² ivme, YZ baskı adamı 4.5 m'den depar (eski 7), jokey 3.2 m içinde, ikinci adam 2.5 m'den depar.
  validate: `CLEAN TACKLE OK` (60 arkadan deneme, faul 0), `STAND TACKLE B OK`. Ana sayfa alt satırı yeni kol düzenini gösterir.
- 2.2.0 (sahip 2026-12-13: "Biraz daha geliştir. Çok güzel olsun"): `shaders/broadcast.gdshader` (kalite ≥ ORTA, CanvasLayer 1, HUD'un
  altında): keskinleştirme, hafif doygunluk/kontrast, yayın renk tonu, vinyet. Çim: makro lekeler + sarı/mavi ton kayması, aşınma
  yumuşatıldı; gündüz çim rengi daha canlı; pozlama [0.9, 1.1, 1.02]. YZ hücumu daha cesur: şut menzili 36 m, olasılık 0.22 +
  yakınlık, kapalı hat çarpanı 0.6.
- 2.3.0 (sahip 2026-12-13: iki tasarım görseli + "NEXT-GEN redesign", aşamalı; motor/oynanış korunur): `ui_art.gd` (`UiArt`: kurgusal
  kulüp armaları forma renk/deseninden, menü simgeleri, cam panel, yıldızlar). Ana sayfa: ortada büyük logo, sol üst profil (kariyer
  kulübü + sıra), 5 renkli karo (HIZLI MAÇ/LİG/KUPA/PENALTILAR/VİTRİN) + hap düğmeler (TAKTİK/KADRO/AYARLAR/ÇIKIŞ), arkada iki takımın
  yıldız oyuncusu 3B (`PlayerModel` poz `arms_crossed`, kenar ışıkları, DOF). TAKIM SEÇİMİ: cam kartlar (arma, yıldız, GÜÇ, HÜC/ORT/DEF,
  ev sahibi dizilişi ◀ ▶ = `user_formation`), VS, simgeli TÜR/SAAT/HAVA, sarı MAÇA BAŞLA. MAÇ ÖNCESİ sekmeleri KADROLAR/TAKTİK/İSTATİSTİK
  (ilk 11 özellik ortalamaları)/FORM (lig tablosu son 5 maç). Yeni KADRO sayfası (18 oyuncu, tüm özellikler, kulüpler arası ◀ ▶).
  HUD: DERBİ rozeti + armalı skor tabelası, sağ üst "DERBİ CANLI HD", alt sol kendi oyuncun / alt sağ rakip top sahibi (arma + kondisyon,
  renkli), renkli yarı saydam dokunmatik tuşlar (ŞUT kırmızı, PAS mavi, KOŞU yeşil) 70 px yukarı. Tekrar: 3 çekim (yan çizgi, kale arkası,
  golcü yakın plan ağır çekim) + sinema şeritleri. Ayarlar: KOL DÜZENİ STANDART/KLASİK (KLASİK: B şut, X orta; `setup_input`), KARE HIZI
  60 (varsayılan)/30 PİL/EKRAN HIZI (`apply_fps`, eskiden 120 Hz ekranda fizik 120), OTOMATİK GRAFİK (`_perf_check`: oyunun 8-28. sn
  ortalama FPS < 40 → kalite bir kademe iner, sonraki maçtan). validate: `MENU 2.3 OK`. Not: validate SIM'de "Çok az şut" önceki
  sürümde de ara sıra (şut [1, 0]) görülüyor.
- 2.4.0 (sahip 2026-12-14: "pas verdiğimde arkadaşım pası alabilsin, ara pasa koşu yönünde yetişsin, oyuncular boş alana koşsun"): pas motoru
  `match.gd`. Kök neden: pas sonrası alıcı insana geçip analog boşken duruyordu; hedef uçuş süresinden bağımsız sabit önden-alma (0.45 s);
  ara pas yalnız hücum yönüne sabit 4-11 m; havadan pası alan arkadaş topa kafa vurup uzaklaştırıyordu. Yeni: `_plan_pass` (top fiziğiyle
  `_roll_solve`/`_roll_time`/`_lob_solve`, alıcının hızıyla yinelemeli varış noktası, mesafeye göre şiddet), `_plan_through` (koşu yönü + yan
  seçenekler, top/koşucu varış eşleşmesi, rakip yetişme payı, şiddet seçimi), `_pass_risk` (koridor: her rakibin çizgiye toptan önce yetişmesi),
  `_choose_pass` (analog konisi → gevşek koni; risk, mesafe, ilerleme, boş alan, pas isteyen, ofsayt), `_receive_point`/`_receiver_move`
  (alıcı topu karşılar, ara pasta koşusunu sürdürür; insan alıcı analog bırakılıp yeniden itilene dek otomatik, `recv_auto`), segment ile top
  yakalama (hızlı top ayaktan geçmez), sert topta ilk kontrol hatası `_heavy_touch`, top yolu önbelleği `_ball_path` (Ball.predict_path), ofsayt
  çizgisi kare önbelleği. Topsuz: `_support_run` (forvet son savunmacı omzunda + savunma arkasına zamanlı koşu `run_t`, kanat çizgiye açılır,
  en yakın iki oyuncu pas istasyonu `_find_station`, diğerleri boş alan `_find_space`, kanattan ortada ceza sahası noktaları `_box_slots`, yığılma
  cezası, ofsayt sınırı), pas isteyen insan takım arkadaşının başında sarı ▼ (`Footballer.set_call`). YZ top sürücü koşucuya ara pası önceler.
  validate: `PASS ...` 10 senaryo + YZ alıcı + hedef seçimi (`PASS ENGINE OK`), `OFFBALL OK`, SIM'de pas isabeti ve koşu sayısı. Cihazda denenmedi.
- 2.5.0 (sahip 2026-12-14: "AAA görsel ve oynanış yenileme", 4 tasarım görseli; bu sürümde yapılanlar): model — ellere başparmak ve boğum,
  vücut yapısı `look.build` (-1 ince … +1 iri; addan türetilir, rng sırası/kadrolar değişmez; DEF/GK iri, MID ince eğilimli) omurga/uyluk
  kemik ölçeğiyle (boyun/baldır ters ölçek). TAKTİK sayfasında oyun planı kaydırıcıları `GS.tac` (SAVUNMA HATTI, BASKI, GENİŞLİK, HÜCUMA
  KATILIM; 0-100, `[taktik]` kaydı) → `Match.tac(team,k)` yalnız insan takımında: savunma çizgisi ±6 m, yanal genişlik ±%16, baskı
  adamının depar mesafesi ve örtücünün topa yakınlığı, koşu sıklığı ±%60 (+3. koşucu). Devre arası paneli `MatchHud.halftime_show`
  (armalar, skor, 6 karşılaştırma çubuğu; 7 sn ya da PAS/A ile geçilir). validate: `TACTICS SLIDERS OK`, `HALFTIME PANEL OK`.
  Araç: `_half_shot.gd`. Yapılmadı: yeni animasyon seti, tünel çıkışı, transfer sistemi, yüz/forma dikiş ayrıntısı.
- 2.6.0 (sahip 2026-12-14: 4 referans görsel + "görseller aynı, değiştir, böyle olsun"): ana sayfa ve TAKIM SEÇİMİ'nde sahibin kendi
  görsellerinden kesilen iki kaptan figürü (`assets/hero_home/away.png` + forma maskesi, `shaders/hero_tint.gdshader` formayı takım rengine
  boyar; marka benzeri işaretler silindi), kutusuz logo `assets/logo_cut.png`. MAÇA BAŞLA / BAŞLAT / KAYDET yeşil. TAKTİK & DİZİLİŞ sayfası
  üç sütun: sol diziliş/tarz/oto + TAKIM GÜCÜ çubukları, ortada perspektif yarı saha (forma + numara + ad/puan, kaleci sarı), sağda OYUN PLANI.
  HUD: üstte eğik yayın çubuğu (organizasyon, "Ev vs Dep", CANLI), tuş simgeleri, joystick okları, "ARA PAS", oyuncu etiketi yeşil ok. Reklam
  panolarının yarısı DERBİ. Yapılmadı: gerçekçi 3B oyuncu/stadyum, para/elmas ekonomisi, TRANSFER, serbest vuruş görünümü.
- 2.6.1 (sahip: "gamepad bağlanınca butonlar kaybolsun"): `MatchHud.pad_mode` — kol bağlıyken ya da koldan herhangi bir tuş/eksen
  girişi gelince dokunmatik analog + tuşlar (duraklat dahil) gizlenir, basılı dokunuşlar bırakılır; ekrana dokunmak geri getirir, kol
  ayrılınca geri gelir. validate: `PAD HIDES TOUCH OK`.
- 2.7.0 (sahip: "geliştir, çok daha gerçekçi olsun"): çim — yumuşak geçişli biçme şeritleri, bakış açısına bağlı çim yatışı,
  yaprak düzeyinde ayrıntı, doygunluğu azaltılmış doğal ton, daha ince/mat çizgiler. Gece: her oyuncunun altında dört köşe projektöründen
  düşen soluk uzamış gölgeler (`Footballer._flood_mat`, kalite ≥ ORTA). Yayın rengi daha az doygun (sat 0.94, kontrast 1.07); seyirci
  renkleri sönük ve kişi başına parlaklık farkı, gece tribün daha karanlık. `player.gdshader` (2.1.0'da yazılan örgü/kıvrım/deri değişiklikleri
  depoda yoktu, bu sürümde eklendi): forma örgüsü + kıvrımlar + bel/yan kapanması, şort/çorap dokusu, deri renk dalgalanması + BACKLIGHT
  ışık geçirgenliği, saç çizgisi kırıklığı ve parlama bandı. Araç: `_real_shot.gd` (TOD=0/1/2). Not: validate `SLIDE X` ara sıra düşüyordu; 3.0.0'da test kurulumu düzeltildi (son dokunuş rakibe, şut tamponu temiz).
  Yapılmadı: yeni model geometrisi/yüzler, animasyon yakalama, stadyum çatısı/gerçek seyirci.
- 2.8.0 (sahip 2026-12-14: "PES ve FIFA gibi olsun", AAA dönüşüm metni; önce oyuncu modelleri): oyuncular artık gerçek insan ağı.
  Kaynak npm `ara3d-data@1.3.0` (CC0, MakeHuman tabanlı temel ağ + hedefler + vekiller + deri dokuları; paketin kodu çalıştırılmadı).
  `tools/players/` (Python) atletik genç erkek gövdesi kurar, 6 yüz/vücut varyantı (Avrupalı ×2, Akdenizli, Afrikalı ×2, Doğu Asyalı),
  vücut vekili male_generic (LOD0) / male1591 (LOD1) + gözler + kaş + kirpik + krampon + 5 saç (short01-04, afro01) üretir,
  MH ağırlıklarını oyunun 18 kemiğine toplar ve A-pozdan dinlenme pozuna taşır; `_import_players.gd` → `assets/players/*.res`.
  İskelet MH oranlarına uyduruldu: kalça 1.02, omuz ofseti 0.13, ön kol 0.27, baldır 0.445 (`L_SHIN`, `LEG` 0.875); prosedürel animasyonlar aynı.
  `player.gdshader`: forma bölgeleri dinlenme konumundan (CUSTOM0) — yaka halkası, kol ucu, şort paçası, tozluk; numara/arma
  silindirik koordinatla; deri dokusu `skin_c`'ye göre tonlanır; saç/kaş/kirpik alfa kesme. `PlayerModel.variant_for` ten + `look.face`
  (addan, `teams.gd`). Godot saat yönü ön yüz: üçgenler ters çevrildi (ilk denemede yüzün içi görünüyordu). Araç: `_face_shot.gd` (ROT).
  Başsız doğrulamada sahte sunucu "mesh_get_surface_count m is null" yazar (yalnız dummy renderer). Cihazda denenmedi.
- 2.9.0 (sahip: "önce oyuncu modellerini ve animasyonları düzelt"): yürüme ve koşu artık gerçek hareket yakalama verisi. Kaynak:
  CMU Graphics Lab Motion Capture Database (ara3d paketindeki retarget edilmiş walk/run kayıtları; yalnız veri okundu, paketin kodu
  çalıştırılmadı). "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF
  EIA-0196217." `tools/mocap/convert_mocap.py` dünya dönüşlerini (q·bias·rotTo(dinlenme, kaynak yön)) oyunun 18 kemiğine yerel
  kuaterniyon olarak çevirir → `scripts/mocap.gd` (WALK 64, RUN 44 kare; sol uyluk öndeyken ph = π/2). `PlayerModel.pose`: ileri
  harekette (`fw` > 0.2) prosedürel döngü yerine mocap, hıza göre yürüme→koşu karışımı (1.8–4.2 m/s), bakış/eğilme üstüne eklenir;
  geri/yan adım, duruşlar (jokey/kaleci) ve tüm eylemler (pas, şut, kayma…) prosedürel kalır. Evre hızı mocap döngüleriyle uyumlu
  (5 m/s'de 0.75 s / kayıt 0.73 s). Araç: `_run_shot.gd` (SPD). Futbola özgü mocap (vuruş, top sürme) yok; yapılmadı.
- 2.10.0 (sahip: "şut ve pas animasyonlarını da gerçekçi yap"): `PlayerModel._kick` yeniden yazıldı — kurulma → topa temas (k≈0.1) →
  yüksek takip (şutta uyluk ~100°, diz düz, ayak bileği gergin) → iniş; destek bacağı topun yanına basıp bükülür, gövde kurulmada vuran
  tarafa açılıp vuruşta karşıya döner, karşı kol dengede yana-yukarı açılır, baş topa bakar. Pas iç ayakla (ayak ucu dışa, `inside`).
  Kök sorun: top t=0'da çıkıyor, bacak geri çekme sonra geliyordu. Artık insan oyuncu tuşu basılı tutarken bacak kurulur
  (`Footballer.set_windup`, `match.gd` şarj sırasında; `_windup` pozu), bırakınca vuruş doğrudan kurulu pozdan temasa geçer (`kick_wu`).
  YZ vuruşları kısa kurulumla başlar. Süreler: pas 0.45, şut 0.6, lob 0.56, aşırtma 0.5, vole 0.56 s. Araç: `_kick_shot.gd` (ANIM=shot/pass).
  Futbola özgü mocap yok; animasyon elle anahtarlanmış (biyomekanik referansla), cihazda denenmedi.
- 2.11.0 (sahip: "kaleci ve kafa animasyonlarını da gerçekçi yap"): plonjon (`dive_low/dive/dive_high`, 1.1 s) — yüklenme (çömel, yana
  eğil, kollar göğüs önünde) → dalış tarafındaki bacakla itiş (gergin), diğer diz kırık → gövde yatay (1.2–1.42 rad), iki el başın
  üstünden birlikte topa, baş topa döner → yere iniş (kalça 0.24 m), kollar topu göğse alır → diz çökerek kalkış (eskiden havada kalıp
  sonunda birden ayağa kalkıyordu). Kafa vuruşu (0.5 s): çömel → iki ayakla sıçra (dizler yukarı, kollar öne-yana kaldıraç), havada gövde/
  boyun geriye gerilir → öne kırbaç, kollar aşağı-geri → dizlerle iniş. Araç: `_gk_shot.gd` (ANIM, SIDE). Elle anahtarlanmış; cihazda denenmedi.
- 2.12.0 (sahip 2026-12-15, video: "kaleden kaleye çok çabuk gidiliyor, pas oyuncuya gitmiyor, donuyor, açılışta godot yazıyor, tablolar
  sola yakın" + ana sayfa görseli "Böyle olsun"): oyuncu hızları gerçek ölçeğe (depar ~8.5 m/s, tempo ~6 m/s; eskiden 10.6/7.2), ivme
  12/16 m/s² (eskiden 18/22), `_run_time` A=7. Pas daha sert (yerde varış hızı 6-10 m/s + şiddet) ve insan pasında açı hatası yarıya.
  Takılma: ara pas planı tek karede 12 ms'ye çıkıyordu (masaüstü; telefonda ~50 ms) → yuvarlanma hesabı tablodan (`_roll_table`,
  S(v)/T(v), ikili arama), ara pas aday adımı 2 m; en kötü kare 5 ms. Oyuncu gövdesi YÜKSEK'te mesafeye göre (`LOD_DIST` 17 m:
  yakında ayrıntılı, uzakta hafif ağ, `visibility_range`). Açılış: Godot yerine siyah zemin + DERBİ logosu (`boot_splash`).
  Menü 1920 kutusu artık ekranda ortalı (`ui` merkez çapalı; 20:9 telefonda sola yaslıydı), maç giriş paneli de. Ana sayfa = sahibin
  görseli `assets/home_bg.jpg` (dinamik yazılar OpenCV inpaint ile silindi; profil, REKOR/GOL/KUPALAR, LİG/KUPA durumu oyunda
  yazılır), görsel genişliğe sığar, dar ekranda bulanık dolgu `home_bg_blur.jpg`; karolar görseldeki yerlerinde saydam düğme
  (`HOME_RECTS`, odakta kenar parıltısı). Kahramanlar 3B/boyalı figür yalnız TAKIM SEÇİMİ'nde. Cihazda denenmedi.
- 2.13.0 (sahip 2026-12-15, başka bir futbol oyununun ekran görüntüsü: "Görüntü sağdaki gibi olsun", "butonlar da aynı olsun. Birebir",
  "donuyor", "pas adamımıza ulaşmıyor, özellikle orta", "uzun basınca uzağa ve sert"): DİNAMİK GENİŞ kamera yüksek/geniş yayın açısı
  (yükseklik 27, tribün tarafı HZ+20, fov 25; sahanın yarısından fazlası görünür). Dokunmatik tuşlar yarı saydam koyu daire + ince açık
  halka + beyaz simge, altında küçük yazı; savunma simgeleri oyuncu silüeti (`_fig`: BASIN koşan, KAYARAK kayan, DEĞİŞ dönen oklar, KAFA
  sıçrayan; `DEF_ICONS`), analog sade gri. Orta: `_lob_solve(d, açı, iniş yüksekliği)` top fiziğiyle; alıcının koşusu uçuş süresiyle
  öngörülür, top kafa hizasına (1.6 m) iner, insan ortasında sapma ~yarı. Uzun basış: orta 30°→17° (sert, düz), havadan pas açısı −14°,
  yerden pasta uzak arkadaş tercih + daha sert (`ch`). Takılma: 60 Hz mantık adımları arasında görsel ara değerleme (`_interp_*`: oyuncu,
  top, kamera; sonraki adım başında mantıksal konum geri yüklenir), iskelet pozu kare başına bir kez (`Footballer._pose_dirty`), kare başına
  en çok 2 fizik adımı, telefonda 3B çözünürlük ölçeği 0.67/0.78/0.87 (`GS.apply_render_scale`), güneş gölgesi tek geçiş (ORTHOGONAL).
  Araç: `_cam_shot.gd` (HUMAN=1, dokunmatik ve savunma tuşlarıyla). Cihazda denenmedi.
- 2.14.0 (sahip 2026-12-15, video: "ekran ağır çekimde, beyaz bir görüntü ekranın yarısını kaplıyor"): beyaz alan = DİNAMİK GENİŞ kamera
  yakın tribünün çatısının içindeydi → kamera yükseklik 24, z HZ+12+odak×0.14 (üst kat HZ+20'de başlar), fov 29. Ağır çekim: telefon düşük
  FPS'te çalışıyor ve `max_physics_steps_per_frame` 2 iken oyun zamanı yavaşlıyordu → 4. Telefonda yük azaltıldı: yayın son işlem gölgelendiricisi
  ve glow kapalı, MSAA kapalı (`msaa_3d.mobile=0`), güneş gölgesi yalnız YÜKSEK'te (70 m), seyirci yoğunluğu [0.18,0.3,0.45], 3B ölçek 0.6/0.7/0.8.
  Ölçüm yalnız lavapipe'ta (gölge en pahalı bileşen); cihazda FPS ölçülmedi. Araç: `_white_shot.gd` (BX, BZ).
- 2.15.0 (sahip 2026-12-15: "donma düzeldi, görüntü ve butonlar eski, geliştir" + başka bir futbol oyununun ekran görüntüsü "Bunun gibi olsun"):
  dokunmatik tuşlar `_draw_touch_btn` ile çizilir: koyu yarı saydam disk, kalın renkli halka (ŞUT kırmızı, PAS yeşil, ARA PAS sarı, KOŞU mavi
  ve en büyük, ORTA gri küçük), üstte renkli üçgen, büyük beyaz oyuncu silüeti (şut vuran adam, pas/ara pas iki adam), altta kalın yazı; yerleşim
  referanstaki gibi (KOŞU sağ alt köşe). Savunma yazıları KAYMA/DEĞİŞ/BASKI/KOŞU/KAFA. Analog: koyu taban + beyaz parlak topuz. Dokunmatik
  açıkken sağ alttaki rakip kutusu gizli. Kamera daha alçak/yakın (yükseklik 17.5, z HZ+11, fov 26.5); telefonda FXAA, 3B ölçek 0.7/0.8/0.9;
  gündüz/akşam pozlama biraz arttı. Cihazda denenmedi.
- 2.16.0 (sahip 2026-12-15: "tribün çok yer kaplıyor, sağdaki gibi", "ekranın alt kısmı görünmüyor", "şutlar sert değil, orta açıyor
  sanki, rövaşata, yarım vole yok"): DİNAMİK GENİŞ kamera sabit ~27° bakışla topla ileri-geri kayar (yükseklik 22, bakış noktası top z−2
  [−16, HZ], kamera z = bakış+44, en çok HZ+17 → çatıya girmez); tribün üstte ince şerit, top yakın taç çizgisindeyken de ekranda.
  Şut hızı 21-33 m/s (eskiden 14-29), hedef yükseklik 0.3-1.75 m (eskiden 2.1'e kadar), "chip" yalnız < 22 m/s. Havadaki topa vuruş
  `_air_shot`: insan top gelirken ŞUT'a basmışsa (buffered) ya da YZ kaleye < 24 m'de ortaya/havadan pasa (%50): top ≥ 1.2 m ve sırtı kaleye →
  rövaşata (`bicycle` animasyonu 1.0 s: sıçrama, gövde geriye, makas, sırt üstü iniş; oyuncu meşgul), ≥ 0.75 m vole, altı yarım vole;
  hız/sapma çarpanları (rövaşata ×0.92 hız, ×1.7 sapma). Animasyon `_kick_shot.gd` ANIM=bicycle ile kontrol edildi. Cihazda denenmedi.
- 2.17.0 (sahip 2026-12-15: "pas adamıma ulaşmıyor", "adam değiştir arkadaki adamı seçiyor, öndekini seçsin", "daha isabetli şut",
  "topu rakipten zor alıyorum, kolay kaptırıyorum"): analog yönünde arkadaş yoksa pas artık boşluğa gitmiyor, en uygun arkadaşa gider;
  insan pasında hedef seçiminde risk ağırlığı 3.2 (YZ 2.6). DEĞİŞ: topun 0.5 s sonraki yerine en yakın, toptan 3 m'den fazla gerideki
  (kendi kalemize doğru) adamlara ceza. İnsan şut sapması ×0.6. Top kapma: insan +0.16 şans, başarıda %75 topu alır (YZ %55), kayarak
  müdahale menzili 1.4 m (YZ 1.15); YZ'nin insandan kapma şansı −0.08, omuz omuza kapma yarıya. Pas hızı ×1.06 denendi, validate ara pas
  testini bozdu, geri alındı. Cihazda denenmedi.
- 2.18.0 (sahip 2026-12-15: "L1'e basınca hâlâ topun arkasındaki adamı seçiyor", "R1 hızlı koşma çalışmıyor"): `_switch_cost` = topa
  uzaklık + toptan 1.5 m'den fazla gerideki (kendi kalemize doğru) adama 1.1/m ceza; hem L1 (`_manual_switch`) hem otomatik değişim kullanır
  (otomatik değişim eskiden kale tarafındaki adama öncelik veriyor ve L1'den 0.6 s sonra seçimi geri alıyordu → L1 sonrası 2.5 s kilit,
  otomatik değişim için fark 4 m). Depar: hız taban×(1.08+0.18×kondisyon), tempo ×0.82 (eskiden 1+0.27×kondisyon / 0.88: kondisyon
  bitince depar tempoyla neredeyse aynıydı); insan kondisyonu depar −0.05/s, dinlenme +0.05/s. Cihazda denenmedi.
- 2026-12-16 (sahip: "değişmedi, iptal et, 8 saat önceki haline getir"): 2.19.0 (güvenli kayıt) geri alındı; oyun 2.18.0 içeriği,
  telefonda güncelleme olarak kurulsun diye `VERSION_CODE` 33 (ad "2.18.0" kaldı).
- 3.0.0 (sahip 2026-12-16: "oyunlar basit, PS4/PS5'teki PES/FIFA gibi olsun"): yayın sunumu. Yeni varsayılan kamera `TV YAYINI`
  (cam_mode 0; eski DİNAMİK GENİŞ artık 1, YAYIN/YAKIN/GENİŞ 2-4; kayıtlar bir kez `kamera3` ile 0'a geçer): bakış noktasındaki görüntü
  yüksekliği `cam_ext` 17.5 m (eski ~26 m, oyuncular ~1.5 kat büyük), top hızı/kale yakınlığı/duran topta +5/+5/+4 m açılır, fov
  uzaklıktan hesaplanır, kamera x = odak×0.8, z ≤ HZ+16. Maç öncesi tören (`_intro_step`, penaltı modunda eski kısa tanıtım): 3.4 s
  havadan stadyum → 5.2 s göz hizası kaydırma, iki takım orta çizgi önünde dizili (`_lineup_place`), altta numara/ad/takım/mevki/puan
  (`MatchHud.lineup_caption`); A/duraklat geçer, `skip_intro()`. Korner: ilk 1.5 s köşe bayrağı arkasından yakın çekim (YZ kornerinde
  bekleme 1.2 s). Gol: 0.9 s sonra sevinen oyuncuya elde taşınan yakın çekim. `cam_cut`: sinematik çekimden yayına kesme. Ver-kaç
  (`_give_and_go`): rakip yarıda yerden pas veren hücumcu %50 (insan takımı %65) arkadaşının yanından boşluğa koşar. HUD oyuncu
  etiketi: `unproject_position` zaten tuval koordinatı, ters dönüşüm kaldırıldı (1080p dışı ekranda etiket kayıyordu). Araç:
  `_tv_shot.gd`. Cihazda denenmedi.

## DOĞRUDAN UYGULAMA (sahip kararı 2026-12-02, tüm depolar için kalıcı)

- 3.1.0 (sahip 2026-12-16: "Oyuncuları da geliştir"): oyuncular. `tools/players/export.py` artık her varyanta `ATHLETE` (göğüs/sırt/V
  gövde, kalın boyun, kollar/bacaklar kaslı) ve `MALE_FACE` (yetişkin, belirgin çene ve elmacık, düz kaş, ince dudak) MakeHuman
  hedeflerini uygular; `native/assets/players/*.res` yeniden üretildi. Kalın boyunda çene altında beyaz yaka şeridi çıkıyordu:
  player.gdshader yaka koşulu `nr<0.106 && y>collar+0.03 || nr<0.094 && y>collar` (ten). PlayerModel: `lineup` (tören, eller arkada),
  bekleme duruşu (ağırlık aktarma, nefes, baş çevirme; `_seed` ile oyuncular eşzamansız), `dribble` (Match top sahibine her kare
  `drib_tgt=1` yazar, Footballer.tick yumuşatır; sol ayak iç dokunuşu + baş aşağı + kollar açık), yeni sevinçler `cel_plane`
  (uçak) ve `cel_fist` (haykırma; parmak kemiği yok, eller açık). Sevinç listesi 7 elemanlı, yine tek rng çağrısı. `_face_shot.gd`
  ANIM/T/CY/CZ/LY ortam değişkenleri. Cihazda denenmedi.
- 3.2.0 (sahip 2026-12-17: "topu rakipten zor alıyorum, kolay kaptırıyorum; pas/orta/ara pas adamımı, şut kaleyi bulmuyor; adam
  değiştirince topun arkasındakini seçiyor; süre ayarlanabilsin, 5 dk başlasın, 30 dk seçilebilsin"): oynanış. `_try_tackle`: insan
  menzili +0.35 m, şans +0.32 ve en az 0.55, kazanınca %88 topa sahip olur, başarısızlıkta sersemleme yarı; YZ insan top sürücüsüne
  −0.24 (önden değilse −0.34), deneme sıklığı yarı, `_steal_checks` insan çarpanı 0.2, insanın ağır dokunuşu ×0.4. Yalnız A (baskı)
  1.7 m'de kendiliğinden faulsüz ayak uzatır. İnsan pası: sapma 0.07 rad×hata (eskiden 0.15), hız sapması 0.05, baskı çarpanı 1.15;
  orta hatası ×0.7 ve orta alıcısı `recv_auto` ile topa koşar. Şut 23-35 m/s (eskiden 21-33), insan hatası ×0.4, aşırı güç eşiği 1.12,
  insan nişan yüksekliği ≤1.85 m. `_switch_cost`: "ön" savunmada kendi kalemiz yönü (top hızlıysa top yönüyle karışık), topun
  gerisindeki oyuncu cezalı (eskiden tersiydi). `DURATIONS` [3,5,8,10,15,20,30], varsayılan 5; kayıt anahtarı `sure_dk` (dakika),
  eski `sure` okunmaz (herkes bir kez 5 dk). Ölçüm aracı `_play_test.gd` (eski→yeni: şut 80 denemede gol 21→36, insan müdahalesi
  143→~170/200, YZ'nin insandan alması 111→~70-90/200, değiştirme doğru). Telefon görüntüsü: `Stadium.phone()` (masaüstünde
  DERBI_MOBILE=1 ile denenir), telefonda FSR 1 [0.7, 0.85, 1.0], en yüksek kalitede parlama, kontrast 1.15/doygunluk ×1.06 (yayın
  katmanı telefonda kapalı), seyirci yoğunluğu [0.2, 0.45, 0.7]; seyirci kartında boy/en farkı, gövde/baş gölgesi, saç, şapka, yüz,
  yaka; LED pano ızgarası uzakta söner (hare). Cihazda denenmedi.
- 3.3.0 (sahip 2026-12-17: "hâlâ çocuk oyunu gibi", "düzgün yap"): görüntü gerçekçiliği. Çatı gölgesi analitik
  (`shaders/roof_shadow.gdshaderinc`, genel uniform `sun_g` = güneşe yön + güç, project.godot [shader_globals]; `Stadium._environment`
  ayarlar, gece 0): saha, tribün, seyirci ve oyuncular çatının altında soğuk gölgede; gölge haritası gerekmez, tüm kalitelerde.
  Ortam ışığı %55 gökyüzünden (gece %25). Telefonda kontrast 1.09, doygunluk [0.93,0.98,0.92] (eski 1.15/×1.06 neon). Gündüz
  güneşi (-45,-26), akşam (-30,-55). Çim zeytin tonu, saha dışı koyu. Ten mat (spec 0.22, rough ≥0.64), kumaş doygunluğu 0.88.
  Beton koyu (0.3), koltuklar soluk, seyircide gündelik giysi ağırlıklı ve koyu; tribün şerit ekranı sönük. Cihazda denenmedi.
- 3.4.0 (sahip 2026-12-18: "F speed ve Derbi senin işin… geliştir sürekli"; turlar hâlinde): dokunuşlu top sürme `Match._dribble`:
  top ayağa yapışık değil, koşarken dokunuşla öne gider ve kendi hızıyla yavaşlar (`DRIB_DECEL` 5.5), oyuncu yetişince yeniden
  dokunur; yönü yalnız dokunuşta değişir; yön değişiminde top erişimdeyse hemen dokunulur (`drib_cd` insan 0.2 / YZ 0.26 s),
  çalımda `drib_force`; 1.6 m/s altında eski yakın kontrol. Ölçüm (`_feel_test.gd`, CPU maçı 8000 kare): top yönü değişen kare
  878 → 117, saniyede ~2.9 dokunuş, top kaybı artmadı; `_play_test` YZ'nin insandan kapması 86 → 73/200. Güneş gölgesi gölge haritası
  kapalıyken (telefonda DÜŞÜK/ORTA) her oyuncuya analitik silüet gölgesi (`Footballer._sun_mat`, `sun_g` yönünden, çatı gölgesinde
  yok; `Stadium.real_sun_shadow(q)`). validate: `DRIBBLE TOUCH OK`. Cihazda denenmedi.
- 3.5.0 (tur 2, hareket hissi): `_accel` koşu yayı — 2.2 m/s üstünde hedef yön hız yönünden > 0.55 rad (insan top sürerken
  0.7) sapınca hız vektörü yanal ivme sınırıyla döner (YZ 11/9 m/s² × hız özelliği, insan ×1.4), keskin dönüşte önce fren
  (20/16 m/s²); kaleci, jokey ve insanın topsuz oyuncusu (baskı/müdahale çevikliği) eski davranışta. Ölçüm `_feel_test`: hız ile
  bakış arası > 60° olan hızlı kareler %2.7-3.4 → %0.8. İnsan pas/şut tuşunu basılı tutarken top ayağın önüne alınır; `_kick` top
  sahibinin önündeki topu en çok 0.85 m'ye çeker (vuruş topa değsin). Cihazda denenmedi.
- 3.6.0 (tur 3, tribün): `stand.gdshader` kartı olmayan koltuklarda oturan seyirci çizer (baş + omuz silüeti, koltuk hash'i
  ile `fill` oranında; ev/deplasman renkleri, gündelik giysi, saç/şapka). Ek geometri yok; `fill` telefon 0.45/0.7/0.75,
  masaüstü 0.5/0.72/0.8. Tribünler boş mavi koltuk yerine dolu görünür. Cihazda denenmedi.
- 3.7.0 (tur 4, dokunmatik analog): parmak halkanın 1.1 katından dışarı çıkınca analog tabanı parmağı izler (ters yöne
  dönmek için parmağı geri yürütmek gerekmez); %10 ölü bölge, tam hız halkanın %80'inde (`STICK_R` 110). validate:
  STICK FOLLOW testi. Cihazda denenmedi.
- 3.8.0 (tur 5, ayak kilidi): CMU koşu kaydında ayak devrin yarısında yerde kalıp yavaş süpürüyordu; 6 m/s koşuda yere
  değen ayak yere göre ~4.2 m/s kayıyordu. `player_model._plant_legs` (≥2.4 m/s ileri koşu): bacak başına basış penceresi
  (merkez evre 3.4 / 3.4+π, yarı genişlik min(1.05, 0.42·devir/hız)); pencerede iki kemikli ters kinematik ayak bileğini
  yerde, kalçanın altından hız × süre kadar geriye süpürür; dışında diz bükülüp ayak kalkar. Kalça basış ortasında en alçak
  (-0.075), uçuşta yüksek (-0.012); iki ayak havada evresi var. Kayma 0.5 m/s (validate: FOOT PLANT). Geliştirme aracı
  `scripts/_slide_test.gd`. Cihazda denenmedi.
- 3.9.0 (tur 6, düşünme takılması): yapay zekâ ara pas ararken her aday nokta için rakip bilgisini ve hızını
  yeniden hesaplıyordu; tek karar masaüstünde 3+ ms (telefonda ~10-15 ms, bir kare düşer). Rakip bilgisi bir kez
  toplanıyor (`_run_time_v`, `_pass_risk_v`), en iyiyi geçemeyecek noktalar erken eleniyor, yuvarlanma tablosuna
  ters tablo (`ROLL_DS`) eklendi (ikili arama yok). Seçim sonucu aynı (`_ai_bench.gd` imzası değişmedi), ara pas
  seçimi 7.7 → 2.0 ms. Araçlar: `scripts/_ai_bench.gd` (pas seçimi süresi), `scripts/_cpu_test.gd` (kare süresi).
- 3.10.0 (tur 7, okunur yazılar): gol/korner/ofsayt bandı ve yorum satırı çim ve tribün üstünde zor okunuyordu.
  Bant yazıya göre genişleyen koyu, altın çerçeveli kutu (kalın kontur); yorum satırı koyu hap. Genişlik değişince
  `_center_lbl` ortalar (Label boyutu sol kenarı tutuyordu). Boşken ikisi de gizli.
- 3.11.0 (tur 8, ekran dışı iskelet): 22 oyuncunun iskeleti her karede kuruluyordu, yayın kamerasında ortalama
  yalnız ~11'i ekranda. `match._cull_poses` kamera görüş hacmiyle (pay 3 m, gerçek güneş gölgesinde 8 m)
  `Footballer.on_screen` ayarlar; ekran dışındakinin pozu ekrana girdiği karede güncellenir (kirli bayrak kalır).
  Tekrar/sinematik `apply_state` etkilenmez. Analitik güneş gölgesi pozdan bağımsız. İskelet işi ~yarıya indi.
- 3.12.0 (tur 9, kaleci duruşu): kaleci hareket yönüne dönüyordu (yana kayarken topa yan/arka dönük) ve sıradan
  oyuncu gibi dik koşuyordu. Artık topa dönük kalıp yana adımlarla kayıyor (`_accel` hizalama yavaşlaması kalecide
  yok; uzak/hızlı koşuda ve topa çıkarken hareket yönüne döner). Top 34 m içinde ve kendi yarısındaysa hazır duruş:
  `PlayerModel.gk_ready` (0..1, `Footballer.gk_tgt`'e saniyede 3 hızla yaklaşır; yalnız "run" animinde, ileri
  koşuda sönümlenir). Konum: top ile iki direk arasındaki açıortay üzerinde. Araç: `scripts/_keeper_shot.gd`.
  Ölçüm (YZ-YZ, 4×30000 kare): gol/şut önce %24, sonra %29 (örnek küçük, fark gürültü sınırında).
- 3.13.0 (code 47): çim biçme şeritleri yumuşatıldı (pitch.gdshader `stripe_k` 0.68, çim dokusu 0.06); koyu gölge bandı gibi durmuyor. `_feel_test.gd` artık `KALECİ: şut, isabetli, kurtarış, gol` satırı yazar (4×30000 karede ~%73 kurtarış, %19 gol/şut — gerçekçi).
- 3.14.0 (code 48): takımlar arası adalet. Boştaki topa artık en yakın oyuncu sahip çıkar (önceden `players` sırası → 1. takım hep önce; BOĞ-BAŞ demo şutları 12–38 idi, şimdi ~24–25). YZ güncelleme sırası her fizik karesinde tersine döner. `_feel_test.gd` HOME_T/AWAY_T ortam değişkenleriyle takım seçer (aynı takım iki tarafta = taraf yanlılığı testi).
- 3.15.0 (code 49): dönüşte yan kayma giderildi. `_accel` yay dalında gövde hedefe değil hız yönüne bakar (dönüş içine en çok 0.45 rad önden); bu dalda hizalama freni ikinci kez uygulanmaz. FEEL kayma>30° %6.2 → %0.4 (kalan çoğu jockey/omuz omuza, bilerek). `_feel_test.gd` KAYMA türü satırı (ai/holder/jockey).
- 3.16.0 (code 50): yayın temizliği. `hud.cine(on)` her `_process` karesinde çağrılır; intro, gol ve tekrar durumlarında mini harita (radar) ile sol/sağ alt oyuncu kutuları gizlenir (refresh bu durumlarda çağrılmadığı için ayrı fonksiyon).
- 3.17.0 (code 51): insan pası analog yönüne gider. `_choose_pass` strict + insan takımında puan = -açı·7 - risk·1.2 - mesafe·0.012 (+ mevcut ofsayt/kaleci/şarj/koşucu ekleri). `_pass_aim.gd` (yeni): gerçek maç anlarında her arkadaşa nişan; isabet %35 → %87, başka arkadaştan ≥20° ayrık hedefte %98–100. `_gpu_stats.gd` (yeni, Vulkan): kare başına çizim çağrısı/üçgen; Q0 ~37 çizim 131k üçgen, Q1 ~43 çizim 174k üçgen.
- 3.18.0 (code 52): dokunmatik duraklatma tuşu tribün üstünde görünmüyordu; koyu, çerçeveli yuvarlak tuş, CANLI rozetinin altında. Yeni ölçüm araçları: `_touch_shot.gd` (insanlı maç + dokunmatik arayüz görüntüsü), `_run_test.gd` (insan topla düz depar; DIFF ortam değişkeni) — Normal'de 23/30 ceza sahasına varıyor (3.2 sahip kararı: YZ insandan zor alır), Zor/Uzman'da 11/30. `_feel_test.gd` DURMA satırı (maç başına 17–22 durma, çoğu gol/taç).
- 3.19.0 (sürekli geliştirme turu 17): uzaktan şut gerçekçiliği. Ölçüm (`_feel_test` yeni `ŞUT MESAFESİ` satırı, 4 maç): şutların en
  çoğu 25 m+ ve bunların ~%26'sı gol oluyordu. YZ 24 m ötesinde şut olasılığı ×0.45; `_shoot` hatasına 20 m ötesi metre başına +0.08.
  Sonra: 25 m+ şut 60'ta 19, golü 3 (~%16), toplam gol maç başına ~2.75. validate CPU maçı kare sınırı +240 s pay (5 gollü maçta
  sevinç/tekrar yüzünden "Maç bitmedi" ara sıra düşüyordu). `_play_test` ŞUT 79/80, KAPMA 168/78 (değişmedi). Cihazda denenmedi.
- 3.20.0 (tur 18): YZ kanat oyunu. `_carrier_ai`: kanattaki (|z|>15, rakip yarıda 10-36 m) DEF/GK olmayan top sürücü içeri kesmek
  yerine çoğunlukla çizgiye iner (wing tarzı 0.75, diğer 0.55 karışım), orta eşiği |z|>17 (eskiden 20). `_feel_test` yeni satır
  `PAS SONUCU` (pas türüne göre arkadaşa ulaşan ya da şuta dönen). 4 maç: orta 6→8.25/maç, ortaların %76'sı ulaşıyor; yerden pas %94.
  Cihazda denenmedi.
- 3.21.0 (tur 19): direkt serbest vuruş. Ölçüm aracı `_fk_test.gd` (POW, OLD=1 eski yol, FKDBG): eskiden 48 insan vuruşunun ~42'si
  barajda (gol ~%2; düz şut + barajdakiler 2.5 m'ye kadar kafa vuruyordu). Yeni `_fk_solve`/`_fk_sim` (`fk_shot` bayrağı, `_shoot` içinde):
  hedef ~2.0 m köşe, yan falso barajın dışından yay, topspin düşürür; top fiziğiyle atış yöntemi, baraj hizası < 2.3 m ise topspin/yükseklik
  artar; dağılım err×1.1+0.35. İnsan serbest vuruşta ŞUT'u basılı tutarak güç ayarlar (kısa: falsolu aşırtma, uzun: sert); YZ de aynı vuruşu
  kullanır. Hızlı şutta (shot_live, >16 m/s) kafa erişimi 2.28 m (eskiden 2.5). Sonuç 144 vuruş: gol %22, baraj %42 (güç 0.5'te gol %33,
  1.0'da %19). Cihazda denenmedi.
- 3.22.0 (tur 20): kornerler ve hava topu. Araç `_corner_test.gd` (YZ kornerleri, 40 deneme): eskiden %38'i gol (savunmacı yerinde
  bekliyor, hücumcu topun ineceği yere koşuyordu; YZ yüksek topa sık rövaşata). Yeni: ortada savunmanın `cross_marker`'ı hedefteki
  hücumcuyu topun ineceği yere izler; `_aerial_duel` (1.7 m içindeki savunmacı savunma/fizik gücüyle kafaya önce çıkar, uzaklaştırır;
  insan hücumcuya −0.08); YZ 1.2-2.28 m topa çoğunlukla kafa, sırtı kaleye ise %10 rövaşata; `_header` dağılımı mesafeye/şut gücüne
  bağlı ve uzaktan yavaş. Sonuç 120 korner: gol %11, savunma uzaklaştırır %45. Cihazda denenmedi.
- 3.23.0 (tur 21): kaleci ortaya çıkar. Orta atılırken savunan kalecinin kararı `cross_claim` (olasılık keeping×0.8; insanın
  kontrol ettiği kaleci hariç); top kaleye 7.5 m ve |z|<8.5 içine iniyorsa kaleci `pass_pt`'ye depar atar (GK erişimi 1.3 m / 2.5 m
  ile alır). `_corner_test` 240 korner: gol %13, kaleci alır %4, savunma uzaklaştırır %45. Cihazda denenmedi.
- 3.24.0: korner yakın çekimi atıcının arkasından, omzunun üstünden ceza sahasına (eskiden kamera kale arkası panoların ardındaydı, panolar görüşü kapatıyor ve atıcı görünmüyordu); fov 50. Cihazda denenmedi.
- 3.25.0 (sahip 2026-12-18: "top yerde zıplayıp sağa sola gitmiyor, havada kayıyor gibi", "ortada oyuncum kafa/rövaşata atıp gol atmıyor", Normal'de savunma sertleşsin: "Evet"):
  top sürme: her dokunuşta top yerden sekiyor (`Ball.bounce`/`hop`, yalnız ağ `mesh.position.y`; mantıksal top yerde) ve dokunuşlar sağ-sol
  değişiyor (`drib_side`, ±0.1-0.19 m). Orta: insanın ŞUT tuşu ortada top gelene dek akılda (2.4 s, eskiden 0.7 s unutuluyordu); ceza
  sahasında ortayı karşılayan insan oyuncu tuşa basmasa da vurur (A basılıysa kontrol eder), sırtı kaleye ise %45 rövaşata; insan kafası
  analogla (boşsa kalecinin uzak tarafı) aşağı ve sert; hava topu düellosunda insan hücumcuya +0.2, kaleci insan ortasına daha az çıkar.
  `_corner_test.gd` HUMAN=1 (SHOOT=1): insan korner golü %12 → %25-33, YZ ~%5-10. Normal zorluk: tepki 0.31, hız 0.99, müdahale 0.52
  (`_run_test` düz deparla ceza sahasına 21/30 → 18/30; Zor 15/30). Cihazda denenmedi.
- 3.26.0: top sürme animasyonu dokunuşa bağlı: Match her dokunuşta `Footballer.drib_touch(side)` çağırır, `PlayerModel.touch_t/touch_side` ile topun bulunduğu taraftaki ayak 0.3 s topa uzanır (eskiden yalnız sol ayak, koşu evresine göre). Cihazda denenmedi.
- 3.27.0 (code 61, sahip 2026-12-19: "R2 çalım olsun, rakip topu alacakken değişik hareketler yapsın, kaptırmasın"): R2 (`JOY_AXIS_TRIGGER_RIGHT`)
  artık `skill` (R3 ve L tuşu da); depar yalnız R1/Shift. `_skill_move` çeşitli çalımlar (`SKILL_MOVES`: vücut çalımı, makas, taban çekiş,
  klasik, Marsilya dönüşü, elastiko; analog geri = geri çekme): insan hepsini yapar, art arda aynısı gelmez, rakip önde/yakınsa dönüşlü çalım
  ağırlıklı; YZ yıldızına göre. Yön analoğun yanı, yoksa rakibin olmadığı taraf. `Footballer.skill_v/skill_dur` çalım yönü korunur (`_accel`),
  top `_dribble`'da çalım yönünde ayakta. `evade_t` (süre + insan 0.15 s): müdahale şansı insan için −0.48 (YZ −0.16), boşa giden müdahaleci
  0.5 s sendeler, kayan rakibi %80 atlar, omuz kapma yok. R2 basılı + rakip 2.6 m içinde: bekleme bitince sıradaki çalım. Yeni pozlar
  `player_model` (stepover/roulette/elastico/ballroll/feint). validate: `R2 SKILL OK`. Cihazda denenmedi.
- 3.28.0 (sahip 2026-12-19: "Donma oluyor, olmasın"; "sen dene, hatalı yerleri düzelt"): motor Godot 4.3 → 4.5.1 (CI, `build_android.sh`,
  `config/features`; betikler `.uid` dosyalarıyla). 4.3 Mobile çizici her yeni çizim hattını ilk çizildiği karede derliyordu (telefonda
  ilk gol/tekrar/uzak oyuncu ağında ani takılma); 4.4+ "ubershader" ile hat derlemesi arka planda, sahne yüklenirken önceden yapılır.
  APK artık `--export-release` (aynı anahtarla imzalı, eski kurulumun üstüne kurulur); hata ayıklama şablonu GDScript'i yavaşlatıyordu.
  Ölçüm (başsız, mantık): kare ort. 1.61 → 1.33 ms, en kötü 8.5 → 6.1 ms. `_hitch_test.gd` (Vulkan, lavapipe): çizimli maçta 9000 kare,
  takılma yalnız açılışın ilk 16 karesinde (4.3'te lavapipe Mobile çizici çöküyordu, 4.5'te çalışıyor). FSR yalnız Forward+'ta var;
  telefonda (Mobile) hata verip çift doğrusal kalıyordu → açıkça çift doğrusal. Cihazda denenmedi.
- 3.29.0 (sahip 2026-12-22: "Sen DERBİ yi geliştir", "Aab olarak ver ... Yükleyeceğim playe"): YZ ceza sahası önünde (17-34 m) önce
  içerideki daha iyi konumdaki arkadaşa pas arar (`_box_pass`), önü boşsa şut yerine topu içeri sürer: ceza sahası içinden şut %25 → %39.
  Gol sevinci kamerası oyuncunun koşu yönünün önünde (yüz görünür; eskiden sırtı), panoların içinde kalır.
  Google Play AAB: `export_presets.cfg` ön ayar 1 "Android Play" (Gradle, AAB, `custom_features="play"`, hedef API 36, internet ve
  REQUEST_INSTALL_PACKAGES izni yok; `OS.has_feature("play")` iken AYARLAR'daki güncelleme düğmesi gizli: Play sürümü kendini güncelleyemez).
  `native/build_android_aab.sh` (şablon kurulumu, compileSdk 36, bundletool ile imza/debuggable/hedef API/sürüm kodu denetimi), CI `aab` işi
  APK işinden sonra, aynı anahtarla imzalar ve `DERBI-Play.aab` olarak derbi-android-latest sürümüne koyar. İmza anahtarı CI önbelleğinde
  (`derbi-godot-pkcs12-debug-v1`, adı "debug", parolası bu depoda açık); Play'de yükleme anahtarı olarak kullanılır, Play Uygulama İmzalama
  şart. Önbellek 7 gün kullanılmazsa silinir: anahtar kaybolursa Play'den yükleme anahtarı sıfırlaması gerekir. Cihazda denenmedi.
- Play yükleme anahtarı (sahip 2026-12-22: "Kalıcı anahtara geçir"; 3.29.0 AAB Play'e yüklenmedi): AAB artık YALNIZ gizli anahtarlar
  `DERBI_UPLOAD_KEYSTORE_B64` + `DERBI_UPLOAD_KEY_PASSWORD` (takma ad `derbiupload`, CN=DERBI Upload) ile imzalanır; yoksa `aab` işi açıkça
  hata verir, AAB yayınlanmaz. Anahtarı `.github/workflows/derbi-upload-key.yml` (elle çalıştırılır) GitHub sanal makinesinde üretir ve
  sahibin `DERBI_SECRETS_TOKEN` jetonuyla doğrudan gizli anahtarlara yazar (dosyaya/kayda konmaz; günlükte yalnız açık sertifika ve
  parmak izi); var olanın üzerine yazmaz; bitince APK/AAB derlemesini başlatır. APK'nın anahtarı (önbellek, CN=DERBI Debug) değişmedi.
  Gizli anahtar geri okunamaz: kaybolursa Play Console'dan yükleme anahtarı sıfırlaması (Play Uygulama İmzalama açık olmalı), sonra iş
  akışı yeniden (önce eski gizli anahtarlar silinir). Anahtarı ve parolasını depoya, günlüğe, notlara asla koyma.
- 3.30.0 (code 65, sahip 2026-12-22: "Derbiyi geliştir. Ama Aab ye dokunma. Güncel Test apksı oluştur."): yayın kamerasında top uzakta
  birkaç piksele iniyordu → `Ball.roll_visual` ağı kameraya uzaklıkla en çok 1.45 kat büyütür (fizik yarıçapı aynı). İsabetli şut artık
  sonuca göre (gol ya da kaleci kurtarışı, `shot_by`/`_count_on_target`); eskiden hedefe göre sayıldığı için istatistikte isabetli şut
  gol + kurtarıştan az çıkabiliyordu. Kafa vuruşu oyuncunun şut sayısına da eklenir. `_play_test` isabeti sonuçtan okur. `_seq_shot.gd`
  (maçtan aralıklı ekran görüntüsü). CI: gönderim iletisinde `[aab yok]` varsa `aab` işi çalışmaz; bu sürüm yalnız APK, Play'deki
  3.29.1 AAB'si değişmedi. Cihazda denenmedi.
- Test APK ayrı uygulama (sahip 2026-12-23: "İmzayı değiştir. Farklı uygulama olarak kuralım"; Play'den kurulu Derbi'nin üstüne yazmak
  istiyordu): APK ön ayarı (preset.0) paket `com.derbi.mobile.test`, görünen ad "DERBİ Test"; imza CI önbelleğindeki ayrı test anahtarı
  (`derbi-test-apk-key-v1`, `~/.android/derbi-test`, takma ad `derbitest`, CN=DERBI Test, parola rastgele ve önbellekte). Play AAB'si
  (preset.1: `com.derbi.mobile`, Play yükleme anahtarı) değişmedi. `build_android.sh` aapt ile paket adını denetler. Test uygulamasının
  oyun içi güncelleyicisi aynı sürümden test APK'sını alır. Önbellek 7 gün kullanılmazsa test anahtarı yenilenir: o zaman test uygulaması
  silinip yeniden kurulmalı (Play sürümü etkilenmez).
- 3.30.1 (code 66, sahip 2026-12-23: "Kale ağını düzelt"): `net.gdshader` ilmeği ters hesaplıyordu (ipler yerine delikler boyanıyor, ağ düz
  beyaz levha görünüyordu). Yeni: 12.2 cm kare ilmek (direklere tam oturur, `goal_x` kale çizgisi), her yüz kendi düzleminde, delikler
  tam saydam, ip pikselden inceyse bir piksel çizilip soluklaşır (uzakta titremez, dolmaz). Araç: `_net_shot.gd` (TOD, HAVA, Q, YON).
  Yalnız test APK'sı (`[aab yok]`). Cihazda denenmedi.
- Testlerden geçen her değişiklik doğrudan varsayılan dala (`main`) birleştirilir ve gönderilir.
- "Birleştireyim mi?", "main'e alayım mı?" gibi onay soruları sorulmaz; PR açılmaz (sahip ayrıca isterse açılır).
- Testler/derleme geçmezse birleştirilmez; hata düzeltilir, tekrar test edilir.
- 3.31.0 (code 67, sahip 2026-12-24: "Gerçek PlayStation havası olsun. Oyuncuların yüzleri topun ilerleyişi, çalım... R2 çalım... Ama oyun
  donmasın... Gol olunca telefon titresin"): oyuncu ağı yeniden (`tools/players/kit.py`: bol forma, kol ağzı/paça/yaka astarı, katmanlı kısa saç
  `crop_V_L.res`, köşe başına ortam kapanması; `CUSTOM0` = dinlenme konumu + kapanma). `PlayerModel.mats`: uzak `player.gdshader` (24 m ötesi),
  yakın `player_near.gdshader`, saç `player_hair/crop.gdshader`; ortak kod `player_common.gdshaderinc`; parametre hepsine `sp()` ile yazılır.
  Kişiye özgü yüz (`face_a/b`), yüz ifadesi (`face_e`, `head_b`, `PlayerModel.life`: göz kırpma, golde bağırma, yalnız `near_cam` iken).
  Forma arkası isim+numara levhası (`plate_*`, tek doku, bütün oyuncular). R2: `SKILL_MOVES` + `_skill_ball` (topun yolu) + `_skill_pose`
  (`_foot_to` ters kinematik: ayak topa gerçekten değer); geri analog drag/cruyff, basılı R2 + boş analog top saklama (`shield_t`). Top: `Ball.om`
  gerçek dönüş (kayma → yuvarlanma), zemin sekmesi, hız izi `ball_trail.gdshader`, yakında gerçek ölçü. Titreşim `GS.buzz` (ayar `titresim`, izin
  export_presets iki ayarda da). Ses: tribün sesi önceden hazırlanmış 3 döngü (`tools/audio/make_sfx.py`); eskiden her kare GDScript'te örnek
  üretiliyordu. Araçlar: `_look_shot.gd` (PART=line/play/goal), `_skill_shot.gd` (MV=...), `_face_shot.gd` (EXPR=...). Görünüm kararını Mobile (Vulkan)
  çizicide ver; gl_compatibility teni ve çimi daha parlak gösterir (`SKIN_AVG_GL`). validate: `SKILL PATHS OK`, `VIBRATION OK`, `SHIRT NAME OK`.
- 3.32.0 (code 68, sahip 2026-12-24: "Yüzleri daha da geliştir"): yakın gövde ağları (`body_V_0`) artık kafasız; kafa ayrı ağ (`kafa_0..14`,
  tene göre `PlayerModel.KAFA`) ve ayrı gölgelendirici `player_face.gdshader` (gözenek, kan rengi, ten altı ışık, iris, diş, kaş/sakal telleri;
  kendi `light()`'ı var, boyunda gövdeyle aynı arka/kenar ışığı şart). Saç: `kabuk_L` (kısa kabuk) + `sac_B_L` (tutam kartları),
  `player_sac.gdshader`; uzakta tek çizim. Eski `hair_*`, `crop_*`, `player_hair/crop.gdshader` ve `face_a/b` silindi. Üretim:
  `tools/players/yuz/` (README), kontrol: `_portre.gd`. Yüzler uydurmadır, gerçek futbolcu yok. Cihazda denenmedi.
- 3.33.0 (code 69, sahip 2026-12-24, telefon videolarıyla: "Adamların yüzü çok garip görünüyor. Kamera önlerinden hızlı geçiyor... top yere değmiyor... Yere değsin, seksin, falso yapsın... Yer ıslaksa yerden su sıçrasın"):
  **Hız**: videoda tören ~12, maç ~17 kare/sn idi; yük ekran kartındaydı. Saha (`pitch_common.gdshaderinc`, kuru `pitch`, ıslak `pitch_wet`), seyirci, tribün ve gökyüzü artık hazır dokulardan okur (`assets/saha/`, üretici `tools/textures/saha_tribun.py`); piksel başına gürültü hesabı geri getirilmez. Telefonda parlama kapalı. `perf.gd` (class `Hiz`, `GS.hiz`) 3B çözünürlüğü maç sürerken ayarlar, yetmezse gölge ve seyirciyi azaltır (`Match.hiz_ozellik`), seçilen kalite adını değiştirmez. AYARLAR > HIZ GÖSTERGESİ altta FPS ve süreleri yazar. Yakın/uzak gövde `PlayerModel.yakin()` ile ekrandaki boya göre seçilir (`Match._cull_poses`), ayrıntılı kafa bütün kalitelerde var. lavapipe'ta BC7 dokular yazılımla çözülür: orada hız ölçerken saha dokularını sıkıştırmasız içe aktar.
  **Gövde**: `kit.py` gövdeyi inceltir, trapezi indirir (NARROW 0.026, BONE_OFS üst kol 0.179), kafa 1.045.
  **Kamera**: tören `TOREN` listesindeki beş sabit çekim, ekrana dokununca geçilir (`Match.dokun`); sevinç ve tekrar `_yakin_cekim` ile objektifi kapatmayan açı seçer; tekrar sırası yan → vuruş yakın → kale arkası.
  **Top**: yerde yuvarlanır, kendiliğinden zıplamaz (`hop` yalnız `Ball.indir` ile havadan alınan top için); sekme `Ball.sek` (step ve predict_path ortak); falso `Match._falso` varış noktasını korur. **Islak**: `islak.gd` tek çizimli damla havuzu, kalite DÜŞÜK'te yok. Denetim: `_top_test`, `_sut_test`, `_toren_shot`, `_tekrar_shot`, `_su_shot`, `_perf_ab`, `_film`; validate'te TOREN KAMERA, TOP YERDE, SU, HIZ AYARI.
- 3.34.0 (code 70, sahip 2026-12-25, başka bir oyunun maç videosuyla: "Rica ediyorum bunun aynısı olsun. Bizimki çok kötü görünüyor", "Bizi bu çirkinlikten kurtar"): görünüş o videoya göre ölçülüp yeniden kuruldu; o oyunun adı, markası, dosyası, oyuncusu kullanılmaz.
  **Kamera** (cam_mode 0): sabit eğim 19.7°, görüş 22.4°, yükseklik 15.7 m, yana dönmez, yalnız kayar; topun önünde yakın tribün `yakin_goster()` ile gizlenir. **Renk**: saha, tribün, seyirci, reklam ışıksız (unshaded) kendi rengini verir, doğrusal ton, sis/parlama yok; koyulaştırma çarpanları `Stadium.koyult()` ile (Mobile'da doğrusal, OpenGL'de sRGB). Çim kareli biçim, kale arkası halı. **Gölge**: telefonda gölge haritası yok; uzak gövdenin yere yatırılmış tek opak kopyası (`PlayerModel.golge_mat`, `oyuncu_golge.gdshader`).
  **Saha kenarı**: iki kat reklam panosu (`pano.png`, üretici `tools/textures/pano.py`, uydurma markalar), LED şerit, direkli bayrak, konfeti, duman. **HUD**: ince skor, soyad etiketi, ayakta güç çubuğu, figürlü dokunmatik tuşlar (`tus.png`, `tools/textures/tus.py`), kadro kartı, renkli geçiş perdesi, yazı tipi Inter (OFL). MİNİ HARİTA ve YORUM YAZISI ayarda, varsayılan kapalı. Tekrar taç çizgisinden 1.9 m yükseklikte.
  **LİG HABERLERİ**: `Competition.league_news()`, lig sayfasında en çok 4 satır. Denetim: `_mac_shot` (ANLAR, TOD, HAVA, Q), `_boy_shot`, `_haber_shot`, `_film` BOLUM=mac.
- 3.35.0 (code 71, sahip 2026-12-25, telefon videosuyla: "Topun akışı hiç gerçekçi değil", "Top ayağından açılmış arkasına dönüyor, direk dönmesin, önce topu kontrol etsin sonra dönsün"): **top hiçbir zaman ışınlanmaz**. Sürmede top düz yuvarlanır, yönü yalnız ayak yetiştiğinde (`DRIB_ERIM` 0.8 m) dokunuşla değişir (`_dribble`); istenen yön (`p.iste`) başkaysa oyuncu önce topa koşar (`_topa_kos`), ilk kontrol yumuşatır, sonra döner.
  Kurallar topun mantıktaki yerini kullanır; mantık yine de sıçrarsa ekrandaki fark `Ball.goz` ile süzülerek kapanır (`goster`, tekrar `gorunen()` kaydeder; santra/duran topta `sifirla()`). Vuruştan önce gövde topla birlikte hedefe döner (`haz`, `_hazirla`; insan en çok 0.16 sn, YZ 0.32 sn). R2 çalımı top ayağa gelince başlar (`skill_ist`). Yuvarlanma sürtünmesi tek yerde: `Ball.surt()` (sürme, pas planı, tahmin aynı). Yeni sahiplikte `drib_owner = null`.
  Yakın taç/kornerde kamera ön tribünün içine girip ekranı karartıyordu: `_yakin_tribun` artık oyunun durumuna değil kameranın duruşuna bakar, o sırada `camera.near` = `YAKIN_KES`. Ölçüm: `_akis_test` (TOH, SN: dakikadaki sıçrama, vuruş yönü), `_donus_test` (dönüş), `_calim_akis_test`, `_donus_film` (önce/sonra), `_sim_bench` (denge), validate içinde "yön değiştirdi" denetimi.
- 3.36.0 (code 72, sahip 2026-12-25, televizyonda çektiği EA FC videolarıyla: "Böyle olsun. Mümkün olduğunca benzet"): yayın görünüşü, ikili mücadele ve menü o videodan ölçülüp kendi çizimimizle kuruldu; EA'nın logosu, yazı tipi, grafiği, gerçek takım/oyuncu kullanılmaz.
  **Kamera** (cam_mode 0, `YAY_*`): 29 m yükseklik, 82 m uzak, görüş 18.2°, x hedefin 0,6'sı, sahaya döner; alt kenarda yakın taç çizgisi görünür. Kale vuruşunda kaleciye 1,1 sn yakın plan, kornerde bayrak arkası + nişan çizgisi (`kose_hedef`, `_kose_ciz`; ŞUT/HAVADAN = nişana orta, PAS = kısa korner), vuruşla yayın kamerasına kesme. **Saha**: 6 m enine şerit, tek LED pano halkası, kale yanı halıları, görevli kartları (`out["yayin"]`).
  **Hız**: yayın kamerasında ekranda ~16 oyuncu var; o uzaklıkta `body_N_2.res` (2400 üçgen, `_lod_uret.gd` üretir, body_N_1 değişirse yeniden çalıştır) ve saçsız çizim (`PlayerModel.yakin(.., uzak)`), gölge hep bu ağdan.
  **Top**: dışarı çıkınca panodan seker, tribüne giderse orada kalır (`Ball._kenar`). **İkili mücadele** (`_temas`): rakip gövdeler 0,74-0,96 m'den yakın duramaz, omuz omuza eğilir (`model.omuz`); YZ önce 1,7 m'de karşılar, sonra yandan girer (`saril_t`). validate "OMUZ OMUZA". Hücumda genişlik 1,2 (son bölgede 0,92), koşu sınırı 1,2 m.
  **HUD**: iki satırlı skor, altta iki oyuncu künyesi ve güç çubuğu, saydam mini harita (varsayılan açık), yerde halka yok. **Menü**: takımlar → `forma` (üç forma: `Teams.forma`, `GS.formalar`, `GS.maclik_formalar()`) → `plan` ("mac" sekmesi); 3B oyuncular maçtaki model, `menu_sahne/menu_zemin.gdshader`. Denetim: `_ikili_test`, `_ikili_shot`, `_kose_shot`, `_an_shot`, `_menu_shot` KISA=1, `_menu_film`, `_film` BOLUM=korner.
- 3.37.0 (code 75; 73 ve 74 kodları `candidate/permanent-test-*` dallarından çıkan aynı kimlikli "DERBİ Test" sürümlerinde kullanıldı, telefonda o varsa düşük kod kurulmaz; sahip 2026-12-25: "Takımlar değişmiyor. Ayrıca gerçek takımlar olsun"): 41 ülke, 43 lig, 694 gerçek kulüp (kaynaklar `docs/LIGLER.md`).
  Değişmeme nedeni: takım sayfasında DEVAM'dan yukarı çıkınca kola ilk gelen ◀ ▶ dizilişi değiştiriyordu, takım oku iki basış daha yukarıdaydı.
  Yeni `sec` sayfası (`_build_sec`, `_sec_ac(yan)`: 0 ev, 1 deplasman, 2 lig/kupa, 3 kadro): ülke → lig → takım; kolda X ev sahibi, Y deplasman, LB/RB ülke.
  ◀ ▶ aynı ligin içinde döner. Kulüp sırası: 0-15 uydurma (eski kayıtlar), sonra `Ligler.ULKELER`; kayıtta `anahtar` ("TR/Galatasaray") durur, sıra kaysa da
  bulunur (`Competition.esle`). Lig = kulübün ligi (≤12 kulüpte çift devre), kupa = ülkenin en güçlü 16'sı ya da 8'i. `Teams.ad_buyuk` (i → İ yalnız TR/AZ).
  Çizim: `shoe_top` (krampon/tozluk sınırı), `sleeve_k` (omuz dikişi), `kit_uv` (desen açısı pikselde). validate: `TAKIM SEÇİMİ OK`, `LİGLER OK`.
  Sezon değişince yalnız `ligler.gd` listeleri güncellenir.
- 3.39.0 (code 79; sahip 2026-12-26: "Yüzleri ve elleri düzelt"): yüzün teni artık elle boyanmıyor; CC0 MakeHuman fotoğraf dokuları yüzün
  açılımına taşınır (`yuz/boya.py`: `yuz_a` açık ten + dudak maskesi, `yuz_d` koyu ten + kabartma, ikisi de ortalamaya bölünmüş; `ayar`
  karşıtlık/doygunluk/parlaklık/kaş). Sakal ve kirli sakal döşenen kıl dokusundan (`kil.png`, sıkıştırmasız), kaş 1024 (sıkıştırmasız),
  saç çizgisi/favori/kulak çevresi (`sac.py`, `scalp_mask`) düzeldi, tek başına bıyık kalktı. Eller: `tools/players/el.py` parmakları
  gevşek ele çevirir ve 6 parmak kemiğine (18..23) ağırlıklandırır; `el_sik(Vector2)` 1 yumruk, 0 gevşek, -0.35 gergin; `B_COUNT` hâlâ 18
  (poz kodu parmakları görmez), yalnız `yakin_mi` iken yazılır. `_el_yon(sol, parmak yönü, avuç yönü)` eli bele/kola/göğse oturtur.
  GL (yerel) çizicide ten telefondakinden parlak görünür: ten ayarı CI'daki vulkan çekimiyle yapılır. validate: `ELLER OK`.
- 3.38.0 (code 78; 76 ve 77 `candidate/permanent-test-76`, `candidate/play-337-77` dallarında; sahip 2026-12-25: "Derbi işine de devam et", önceki soru: oyuncuların yüzleri ve hareketleri):
  **Gövde** (`tools/players/beden.py`, son adım): omuz çizgisi boyundan iner (eskiden askı gibi düzdü), önkol/bilek/diz insan ölçüsünde, boyun ince, göğüs-sırt biçimi, tene oturan fitilli yaka bandı. CUSTOM0 değişmez, forma bölgeleri aynı kalır; `boyun(R)` kafa ağlarında (`yuz/kafa.py`) ve gövdede aynı kaymayı verir, dikiş açılmaz.
  **Kumaş** (`tools/players/kumas.py` → `kumas.png`): yerine göre çizilmiş kıvrımlar (koltuk altı, bel, kasık), `kumas()` (player_common), `kum_yon` oyuncudan oyuncuya aynalar. `krampon()`: taban, bağcık, yan çizgi. Arma/numara açısı pikselde (`kit_uv`), yan dikişte çizgi olmaz.
  **Yüz**: kısa çene, dar burun, düz ağız köşesi, ince kaş; `yas` kırışık miktarı, parlama azaldı ve gözenekle bozuldu; `life()` duran yüzde hafif kararlı ifade.
  **Beden dili** (`PlayerModel.J_*`, `_jest_pose`, `_el_to` kol ters kinematiği, `_agirlik`): Match `p.bekle` yazar (1 oyun durdu/top 42 m'den uzak, 2 tören), `Footballer._jest_adim` seçer ve yumuşatır; seçim `_jr()` ile, maçın `rng` sırası bozulmaz. Pas isteyen kolunu kaldırır, topsuz oyuncu omzunun üstünden bakar, `_uslup` koşu üslubu.
  `kontrol_et` (`_gain`): topu ayak içi/uyluk/göğüsle alma, YALNIZ görünüş (top ve sahiplik aynı). Düşme |side| 2: sırtüstü, bacağını tutar. Yeni sevinçler `cel_kulak`, `cel_arma`, `cel_kucak`. Menüde iki oyuncu ayrı duruşlarda (`main_menu._process`).
  validate: `BEDEN DİLİ OK`. Araçlar: `_beden_shot`, `_jest_shot` (LISTE/ANIM), `_film` BOLUM=durus. Hız 3.37.0 ile aynı (CI ölçümü), `_donus_test` çıktısı birebir aynı.
