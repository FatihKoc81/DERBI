# DERBİ — Yerel 3D Futbol (Godot 4.3, Android telefon)

Konsol tarzı (PES / FIFA / eFootball benzeri türde, tamamen özgün) gece maçı futbol oyunu. Gerçek kulüp, oyuncu ya da marka yok.

## Oyun
- Ana menü: HIZLI MAÇ (ev sahibi / deplasman kulübü, maç türü HAZIRLIK / KUPA MAÇI / PENALTILAR, saat, hava), LİG, KUPA, PENALTI ATIŞLARI, VİTRİN MAÇI (CPU-CPU), TAKTİK, AYARLAR (zorluk, süre, kamera, grafik, saat, hava, sesli yorum); rekor ve kupa vitrini.
- LİG: 16 kulüp, tek devre 15 hafta. Kullanıcının maçı oynanır ya da simüle edilir; diğer maçlar güç farkına göre Poisson dağılımıyla simüle edilir. Puan tablosu (O G B M AG YG AV P), son maç, gol krallığı, sezon sonu şampiyonluk ve yeni sezon.
- KUPA: 16 kulüp tek maç eleme (SON 16 → FİNAL), eşitlikte uzatma ve penaltılar, final tarafsız sahada; eleme ağacı, elenince kalan turlar simüle edilir.
- Kariyer (lig, kupa, kupa vitrini) `user://derbi_kariyer.cfg` dosyasında; maç bitince sonuç ve golcüler lige / kupaya işlenir, ilgili sayfaya dönülür. Kullanıcı deplasman takımını da yönetebilir.
- TAKTİK: diziliş, oyun anlayışı, otomatik oyuncu değişikliği; saha çiziminde ilk 11 ve güçleri (maç içinde DURAKLAT menüsünden de değişir).
- 16 kurgusal kulüp: ilk 11 + yedekler, istatistikler (hız, pas, şut, savunma, kalecilik), 6 diziliş (4-3-3, 4-4-2, 4-2-3-1, 3-5-2, 4-1-4-1, 5-3-2), 5 oyun anlayışı. Forma çakışmasında deplasman ya da üçüncü forma (`Teams.match_kit`).
- Maç: iki devre (4/6/8/10 gerçek dakika → 90 oyun dakikası), uzatma dakikaları, kupada uzatma devreleri ve penaltı atışları, oyuncu değişikliği, yorgunluk, oyuncu puanları, maçın oyuncusu, sonuç ekranı (topla oynama, şut, isabet, pas, korner, faul, gol atanlar).
- Kurallar: taç, korner, kale vuruşu, serbest vuruş (baraj), penaltı, ofsayt, avantaj, sarı / kırmızı kart.
- Takım yapay zekâsı: kayan blok, baskı + kapatma, ikili mücadele, forvet koşuları, top sürme, pas yolu güvenliği, ara pas, orta, uzaktan şut, kafa vuruşu, baskı altında uzaklaştırma. Pas, orta ve şut isabeti oyuncu istatistiğine, mesafeye ve baskıya bağlı (isabetsiz şut, kornere çelinen top).
- Kaleci: açı kapatma, şut yörüngesi tahmini, uçma, yakalama ya da kornere / auta çelme, oyuna sokma.
- Top fiziği: yerçekimi, hava direnci, Magnus (falso), sekme, ıslak zemin, direk / üst direk, file.
- Gol sonrası ağır çekim, sevinç, kale arkası kamerasıyla TEKRAR (A ile geç).
- Yayın tarzı skor tabelası, maç başlığı (LİG • 5. HAFTA gibi), radar, kondisyon ve şut gücü çubuğu, yorum bandı.
- Türkçe sesli yorum: oyuncu adlarıyla gol, kurtarış, kart, devre ve penaltı anlatımı (cihazın metin okuma motoru; Türkçe ses yoksa yalnız yazı). AYARLAR → SESLİ YORUM.
- Kapalı stadyum, tezahürat yapan seyirci, LED panolar, gündüz / akşam / gece ışığı, yağmur; prosedürel sesler.
- Kamera: YAYIN / YAKIN / GENİŞ (SELECT/BACK veya C ile değişir).

## Kontroller
| Kol | Hücum | Savunma |
|---|---|---|
| Sol çubuk / D-pad | Hareket | Hareket |
| A | Pas (basılı = güç) | Basılı: baskı / müdahale |
| B | Şut (basılı = güç) | Kayarak müdahale |
| X | Havadan pas / orta | Kafa vuruşu |
| Y | Ara pas | İkinci oyuncuyla baskı |
| RB / RT | Koşu | Koşu |
| LB | Oyuncu değiştir (çubuk yönüne) | Oyuncu değiştir |
| LT + B | Plase (falsolu) şut | – |
| START | Duraklat | |
| SELECT / BACK | Kamera | |

Klavye: WASD/oklar, J pas, K şut, U orta, I ara pas, Shift koşu, Q değiştir, E plase, Esc duraklat, C kamera.
Kol bağlı değilse dokunmatik çubuk ve düğmeler çıkar (düğme adları hücum/savunmaya göre değişir).

## Doğrulama ve derleme
```bash
godot --headless --editor --path native --quit
godot --headless --fixed-fps 60 --path native --script res://scripts/validate.gd   # menü, tam CPU maçı, kol testleri
GODOT_BIN=godot ANDROID_HOME=... native/build_android.sh                          # APK (imza anahtarı gerekir)
```
CI: `.github/workflows/godot-android.yml` — doğrulama, APK dışa aktarımı, `derbi-android-latest` sürümü.

## Bilinen sınırlar
- Oyuncu modelleri prosedürel iskelet; hareket yakalama animasyonu yok.
- Çevrim içi oyun, transfer ve çok sezonluk kariyer (oyuncu gelişimi) yok.
- Sesli yorum cihazda Türkçe metin okuma sesi kurulu olmasına bağlı; gerçek cihazda denenmedi.
- Gerçek cihazda FPS ölçülmedi.


## Kayıt güvenliği (2.19.0)
Ayarlar ve kariyer verileri güvenli geçici dosya yazımıyla kaydedilir. Önceki kayıt `.bak` uzantısıyla korunur; ana dosya bozulursa oyun yedeği otomatik geri yükler. Sürüm geçmişi için `CHANGELOG.md` dosyasına bakın.
