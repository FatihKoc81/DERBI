# Controller — Gizlilik Politikası

**Güncellenme:** 29 Aralık 2026

Controller, Fatih KOÇ tarafından geliştirilen ve Android telefonlar ile Android TV cihazlarında desteklenen USB veya Bluetooth kontrol cihazı tuşlarını eşleştirmeyi sağlayan ücretsiz, çevrimdışı bir yardımcı uygulamadır. Uygulama özellikle engelli kullanıcıları hedefleyen bir erişilebilirlik aracı değildir.

## Kullanılan veriler
- Kullanıcının seçtiği fiziksel kontrol cihazının adı ve Android cihaz tanımlayıcısı, kullanıcı tarafından açıkça tercih edilen tuş kodu/eşleme eylemi, eşleme etkinliği ve izin onayı cihazın özel uygulama deposunda tutulur.
- Tuş tanıtma ve tanılama sırasında seçili fiziksel kontrol cihazından alınan tek tuşun kodu geçici olarak gösterilir. Tuş geçmişi, şifre, ekran görüntüsü, ekran metni veya başka uygulamaların içeriği kaydedilmez.
- Tamam eylemi atanırsa Android erişilebilirlik hizmeti, geçici olarak odaklanmış erişilebilir öğeye tıklamaya çalışır; görüntü veya içerik depolamaz.
- Uygulama internete bağlanmaz, ağ izni istemez; hesap, kişisel profil, konum, reklam veya analiz SDK’sı yoktur. Hiçbir veri toplanıp sunucuya gönderilmez, üçüncü kişilerle paylaşılmaz veya satılmaz. Gizlilik politikası bağlantısı yalnız açık kullanıcı tıklamasıyla varsayılan tarayıcıda açılır.

## Erişilebilirlik ve kontrol
Erişilebilirlik yalnız kullanıcı uygulama içindeki açıklamayı kabul eder ve Android’in kendi ayarlarından ilgili hizmeti etkinleştirirse çalışır. Kullanıcı başka bir uygulamadayken seçili kontrol cihazının kullanıcı tarafından atanmış desteklenen tuşlarını algılayabilmek, ilgili kısayolu engellemeye çalışmak ve açıkça seçilen Geri, Ana sayfa, Tamam veya diğer görevleri gerçekleştirmek için kullanılır. Bu işlem Android’in standart erişilebilirlik API’leriyle sınırlıdır. Üretici tarafından Android'e gelmeden işlenen TV kısayolları değiştirilmez. Analog eksenler sistem genelinde yeniden atanmaz.

## Verilerin silinmesi
Kullanıcı ayarlardaki "Tüm atamaları temizle" düğmesiyle seçili kontrol cihazının atamalarını kaldırabilir. "Gizlilik ve izinleri geri çek" içinden izni ve eşlemeyi kapatabilir veya Android ayarlarından erişilebilirlik hizmetini devre dışı bırakabilir. Uygulamayı kaldırmak ya da Android uygulama ayarlarından verileri temizlemek tüm yerel kayıtları kaldırır. Sunucu kaydı bulunmaz.

## İletişim
Sorularınız için uygulamanın Google Play geliştirici iletişim adresini veya [geliştirici profiline](https://github.com/FatihKoc81) başvurabilirsiniz.

## Privacy summary (English)
Controller is an offline Android controller-button remapper, not a disability-specific accessibility tool. Device choices and explicitly chosen mappings remain on the device. No data is transmitted, shared, sold, or collected by a server; no advertising or analytics. Android accessibility key filtering and transient focused-element interaction are enabled only after prominent in-app disclosure and explicit user consent plus Android settings activation. Users can disable the service, withdraw permission, delete mappings, or uninstall. OEM-reserved shortcuts may be unavailable to ordinary Android apps.
