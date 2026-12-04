# DERBİ — Yerel 3D Futbol (Godot 4.3, Android telefon)

Konsol tarzı (PES / FIFA / eFootball benzeri türde, tamamen özgün) gece maçı futbol oyunu. Gerçek kulüp, oyuncu ya da marka yok.

## Oyun
- Ana menü: stadyum arka planı, HIZLI MAÇ (ev sahibi / deplasman takım seçimi), VİTRİN MAÇI (CPU-CPU), AYARLAR (zorluk, süre, kamera, grafik), rekorlar.
- 8 kurgusal kulüp, her birinde 11 isimli oyuncu, istatistikler (hız, pas, şut, savunma, kalecilik) ve diziliş (4-3-3, 4-4-2, 4-2-3-1).
- Maç: iki devre (4/6/8/10 gerçek dakika → 90 oyun dakikası), devre arasında taraf değişimi, sonuç ekranı (topla oynama, şut, isabet, pas, korner, faul, gol atanlar).
- Kurallar: taç, korner, kale vuruşu, serbest vuruş, penaltı (ceza sahasında faul), ofsayt, faul / sarı kart bildirimi.
- Takım yapay zekâsı: topa göre kayan blok, baskı + kapatma, adam adama, forvetlerin ofsayt çizgisinde koşuları, top sürme (rakipten kaçınma), pas yolu güvenliği, ara pas, orta, uzaktan şut, kafa vuruşu.
- Kaleci: açı kapatma, şut yörüngesi tahmini (falso dahil), sağa/sola uçma, yakalama ya da çelme, ceza sahasında topu alma ve oyuna sokma.
- Top fiziği: yerçekimi, hava direnci, Magnus (falso), sekme, yuvarlanma, direk/üst direk sekmesi, file.
- Gol sonrası ağır çekim, sevinç koşusu, kale arkası kamerasıyla TEKRAR (A ile geç).
- Yayın tarzı skor tabelası, dakika, radar, kondisyon ve şut gücü çubuğu, yorum bandı.
- Prosedürel sesler: tribün uğultusu (heyecana göre), vuruş, düdük, direk, file. Tribünde zıplayan seyirci (shader).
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
- Oyuncu modelleri prosedürel (eklemli basit şekiller), hareket yakalama animasyonu yok.
- Sezon/turnuva modu, oyuncu değişikliği, taktik ekranı ve çevrim içi oyun henüz yok.
- Gerçek cihazda FPS ölçülmedi.
