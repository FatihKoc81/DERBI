# DERBİ 3.45.0 (97)
Taban: Play 3.44.2/96 kaynak dalı `candidate/derbi-play96-update-button` / `5c7bca5016d4e1b017bc35f5c2f35e9a0ed80103`. Bu dal yalnız kaynak/yerel doğrulama içindir; paket `com.derbi.mobile`, Play ve imza işlemi yoktur.

## Tasarım araştırması
- [eFootball](https://play.google.com/store/apps/details?id=jp.konami.pesam), [resmî v6 oyun mekaniği](https://www.konami.com/efootball/en/page/v6/versioninfo_v6-00): akıcı kontrol, açık pas koridorlarına hareket ve takım savunması.
- [EA SPORTS FC Mobile](https://play.google.com/store/apps/details?id=com.ea.gp.fifamobile), [oyun planları](https://www.ea.com/games/ea-sports-fc/fc-mobile/news/fcm27-game-plans-deep-dive): pas yardımı, kompakt savunma, takım taktikleri.
- [Dream League Soccer](https://play.google.com/store/apps/details?id=com.firsttouchgames.dls7): hareket, şut, kurtarış, sevinç, yorum.
- [Score! Match](https://play.google.com/store/apps/details?id=com.firsttouchgames.smp): hızlı maç, formasyon/oyuncu rolleri.
- [Godot MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html), [Android performance](https://developer.android.com/games/sdk/performance-tuner/custom-engine): kalite katları, toplu çizim, görüş dışı ayrıntı azaltma. Bu oyunların özel kaynakları, sesleri, grafikleri ve markaları kullanılmadı.

## Değişiklik
- Çim/doku tonu, biçim bantları ve seyirci yoğunluğu güncellendi; mevcut animasyonlu MultiMesh kullanılır, düşük/orta/yüksek ayrıntı ayrılır.
- Panolar FK GAME ve özgün adlarla yeniden üretildi.
- Yayın kamerası daha yüksek, geniş ve kare süresine bağlı olmayan kritik sönümlü takip; mevcut gol/tekrar yolları korunur.
- Seçili oyuncunun halkası, baş işareti, kendi görünüm parametrelerinden çizilen küçük avatar, numara/ad, harita (kolda sağ altta; dokunmatik kontrol ile çakışmaz) ve kısa Türkçe olay yorumları.
- Boy/en oranı ve hıza bağlı koşu ritmi, grafik seviyesine göre model ayrıntısı; önceki pas/şut/kayma/sevinç animasyonları korunur.
- Daha geniş çapraz destek noktaları, açık alan tercihi, bir önceki pas istasyonu için kararlılık; topun düşük hızda yavaşlaması duyarlı.
- A pas, X şut, B orta, Y ara pası, A+X defans bileşimi değiştirilmedi.
- 16 özgün takım korundu; gerçek ülke/lig/klüp/ad tabloları kaldırıldı. Desteklenmeyen eski kariyer kaydı yerel `derbi_legacy_career_v96.cfg` dosyasında korunur; özgün kariyerlerden ilerleme korunur.
- Önceki görüntülerde gerçek oyuncu olmaması ve ticari hakları bağımsız olarak doğrulanamadığından ana menü arka planı özgün geometrik ilustrasyonla, aynı etkileşim dikdörtgenlerinde yeniden üretildi. Kullanılmayan eski kaptan görselleri export dışı.

## Varlık kaynakları ve hakları
| Yol/varlık | Kaynak | Hak durumu |
| --- | --- | --- |
| `assets/home_bg*.jpg` | `tools/textures/home97.py`, bu dalda üretilen orijinal çizimler | FK GAME için özgün |
| `assets/saha/pano.png` | `tools/textures/pano.py`, yeni özgün marka/işaretleri | FK GAME için özgün; yazı tipi OFL |
| Çim ve tribün doku atlası/dinamik shader, radar, avatar, özgün takım armaları | `tools/textures/saha_tribun.py`, oyun kaynak kodunda üretim | Proje üretimi |
| `assets/players/` ağlar/dokular | MakeHuman tabanlı ara3d-data@1.3.0; Data Collection AB, Joel Palmius, Jonas Hauquier, klasör LICENSE.txt | CC0-1.0, mevcut kaynak |
| Koşu/yürüme | `scripts/mocap.gd`, `tools/mocap/convert_mocap.py` | [CMU Motion Capture Database](https://mocap.cs.cmu.edu/), NSF #0196217: ticari ürüne dahil etme serbest, hareket verileri işlenmiş halde bile doğrudan satılamaz; CC0 değildir. Mevcut veriyi kullanır, yeni hareket dosyası alınmadı. |
| Pas, şut, kayma, sevinç, diğer mevcut animasyonlar | `scripts/player_model.gd`, `scripts/footballer.gd`, mevcut özgün iskelet/poz kodu | Proje üretimi |
| Ses efektleri | `tools/audio/make_sfx.py`, `assets/audio/` | Proje sentezi; kayıt/müzik eklenmedi |
| Inter Display | `assets/fonts/LISANS.txt` | SIL OFL 1.1; ticari kullanım serbest |
| DERBİ logosu/ikonları | Önceki FK GAME marka malzemesi, repo branding | Kullanıcının proje markası; yeni üçüncü taraf varlık eklenmedi / bağımsız hak kaydı yok |
| Önceki kaptan fotoğraf benzeri görseller | Önceki kullanıcı sağladığı görseller; hak/kişiler bağımsız doğrulanamadı | Kullanılmayan hero_*.png dışa aktarma dışı, ana menü fotoğrafı değiştirildi. |

## Doğrulama sınırları
Godot 4.8 yerel headless koşumu; repo CI motoru 4.5.1. Headless gerçek GPU renderi değildir. Fiziksel Android veya Android emülatörü yok; gerçek cihaz FPS ve fiziksel kol doğrulaması yapılmamıştır. Kalite hedefi 30/60 FPS'dir; ölçülmüş değer değildir. İmzalı Android üretim veya Play işlemi yok.

## chatgpt/derbi-gorunum (97 sürümü korunur)
- Sahanın mevcut dokusu ve çizgileri üzerinden hafif farklı çim tonu/nem bölgeleri; ortak zemin ve analitik oyuncu gölgesi aynı renk fonksiyonu.
- Gündüz/akşam/gece dolgu ışığı ölçülü azaltıldı; mevcut yönlü ışık, gölgeler ve hava durumu korundu; uzaktaki futbolcunun emisyonu azaltıldı.
- Alt tribün ve teknik alan: özgün, gerçek hacimli düşük çokgen baş/gövde/kol/bacak. Düşük kalite 17 teknik alan modeli; orta/yüksek sınırlı, seyrek 3B modeller + kalan animasyonlu kart kalabalığı; kalite düşürme adaptasyonu korundu.
- Orta/yüksek künye: mevcut oyuncunun CC0 yüz/gövde/saç ağı ve izole malzemeleri 96×96 portrede bir kez çizilir. Önbellek en fazla 32; düşük kalite ve headless önceki çizim. Oyun iskeleti, fizik, kural ve giriş verisine müdahale yok.
- Yeni varlıklar kodla özgün FK GAME üretimi: tribün insan ağı ve gölgelendiricisi, mevcut oyuncu modelinden elde edilen portre. Harici ses/model/logo eklenmedi. Önceki lisans tablosu aynen geçerli.
- CI gerçek maç sahnesi baseline/candidate karşılaştırır; yazılım GLES/masaüstü ölçümü telefonda FPS garantisi değildir. APK imzalanmaz, Play'e yüklenmez. Kullanıcının son eklediği altı panelli hedef görüntü incelendi; özgün renk/yayın düzeni esas alındı, hedefin ticari unsurları depoya eklenmedi. Önceki sürümle motor karşılaştırması ve özel hedef-görüntüsü karşılaştırması; birebir benzerlik iddia edilmez.
- Hedefin doğal zeytin-yeşil saha paletine yaklaşıldı; oyun olayları için futbolcunun yanında kısa Türkçe yorum balonu, kadraj dışındaysa normal üst yorum. Ses, yorum sıklığı, oyun kuralları ve olay kaynakları aynı.
- İlk gerçek motor görüntüsü referansla karşılaştırıldığında tribün kadrajın dışında kalmıştı; yüksek yan yayın kamerasının merkezi hafifçe yukarı, merceği biraz geniş alındı. Kısa, açık futbolcu gölgeleri ve daha koyu, zeytin ağırlıklı gündüz çimi; fizik ve kadraj dışı top güvenlik payı korunur.
