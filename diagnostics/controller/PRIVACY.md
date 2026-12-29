# Controller — Gizlilik Politikası

**Güncellenme:** 29 Aralık 2026

Controller, Fatih KOÇ tarafından geliştirilen ve Android telefonlar ile Android TV cihazlarında desteklenen USB veya Bluetooth kontrol cihazı tuşlarını eşleştirmeyi sağlayan ücretsiz, çevrimdışı bir yardımcı uygulamadır. Uygulama özellikle engelli kullanıcıları hedefleyen bir erişilebilirlik aracı değildir.

## Kullanılan veriler
- Kullanıcının seçtiği fiziksel kontrol cihazının adı ve Android cihaz tanımlayıcısı, kullanıcı tarafından açıkça tercih edilen tuş kodu/eşleme eylemi, eşleme etkinliği ve izin onayı cihazın özel uygulama deposunda tutulur.
- Tuş tanıtma ve tek tuş tanılama sırasında kullanıcının seçtiği fiziksel kontrol cihazından alınan tek tuşun kodu geçici olarak gösterilir. 1.0.2 ve sonraki sürümlerde, kullanıcı özellikle "Hangi koldan geliyor?" testini başlattığında bağlı gerçek oyun kollarından ilk alınan tek olayın Android giriş kimliği, kodu ve kaynağı geçici olarak gösterilir. Görsel oyun kolu testi ise yalnız uygulama ön plandayken Android tarafından gönderilen gerçek tuş/eksen olaylarını ve son aşağı/yukarı durumunu geçici olarak gösterir; sistem genelinde eşleme yapmaz. Android tarafından bildirilen cihaz yetenekleri, ayrı girişleri ayırt etmek için cihazın yerel uygulama ayarlarında tanımlayıcıyla birlikte tutulabilir. Tuş geçmişi, şifre, ekran görüntüsü, ekran metni veya başka uygulamaların içeriği kaydedilmez.
- Tamam eylemi atanırsa Android erişilebilirlik hizmeti, geçici olarak odaklanmış erişilebilir öğeye tıklamaya çalışır; görüntü veya içerik depolamaz.
- Uygulama internete bağlanmaz, ağ izni istemez; hesap, kişisel profil, konum, reklam veya analiz SDK’sı yoktur. Hiçbir veri toplanıp sunucuya gönderilmez, üçüncü kişilerle paylaşılmaz veya satılmaz. Gizlilik politikası bağlantısı yalnız açık kullanıcı tıklamasıyla varsayılan tarayıcıda açılır.

## Erişilebilirlik ve kontrol
Erişilebilirlik yalnız kullanıcı uygulama içindeki açıklamayı kabul eder ve Android’in kendi ayarlarından ilgili hizmeti etkinleştirirse çalışır. Kullanıcı başka bir uygulamadayken seçili kontrol cihazının kullanıcı tarafından atanmış desteklenen tuşlarını algılayabilmek, ilgili kısayolu engellemeye çalışmak ve açıkça seçilen Geri, Ana sayfa, Tamam veya diğer görevleri gerçekleştirmek için kullanılır. Bu işlem Android’in standart erişilebilirlik API’leriyle sınırlıdır. Üretici tarafından Android'e gelmeden işlenen TV kısayolları değiştirilmez. Analog eksenler sistem genelinde yeniden atanmaz.

## Verilerin silinmesi
Kullanıcı ayarlardaki "Tüm atamaları temizle" düğmesiyle seçili kontrol cihazının atamalarını kaldırabilir. "Gizlilik ve izinleri geri çek" içinden izni ve eşlemeyi kapatabilir veya Android ayarlarından erişilebilirlik hizmetini devre dışı bırakabilir. Uygulamayı kaldırmak ya da Android uygulama ayarlarından verileri temizlemek tüm yerel kayıtları kaldırır. Sunucu kaydı bulunmaz.

## İletişim
Sorularınız için uygulamanın Google Play geliştirici iletişim adresini veya [geliştirici profiline](https://github.com/FatihKoc81) başvurabilirsiniz.

## Privacy summary (English)
Controller is an offline Android controller-button remapper and foreground visual controller tester, not a disability-specific accessibility tool. In version 1.0.2 and later, optional one-event diagnostics show only the next observed gamepad event; the visual test displays real button and axis events only while its screen is in the foreground and global mapping is disabled. Device choices and explicitly chosen mappings remain on the device. No data is transmitted, shared, sold, or collected by a server; no advertising or analytics. Android accessibility key filtering and transient focused-element interaction are enabled only after prominent in-app disclosure and explicit user consent plus Android settings activation. Users can disable the service, withdraw permission, delete mappings, or uninstall. OEM-reserved shortcuts may be unavailable to ordinary Android apps.

USB receiver diagnostic is optional and foreground-only. It accepts only the selected VID 2064/PID 571 interface when its HID report descriptor validates exclusively as an ordinary gamepad/joystick. Android supplies its USB permission UI. No keyboard, media or system-control interfaces are intentionally read. Report values exist only in memory and on the current test screen; no report bytes, identifiers, logs, or network transfers are retained. A separate explicitly confirmed exclusive test may temporarily detach the selected gamepad driver; sessions close on stop, detach, loss of focus/background, or timeout. No touch/keyboard event is injected by this test.
