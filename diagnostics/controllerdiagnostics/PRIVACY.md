# Controller Diagnostics — Gizlilik Politikası / Privacy Policy

Güncellenme: 29 Aralık 2026

Controller Diagnostics, Fatih KOÇ’un Android telefon ve Android TV için bağımsız, ücretsiz ve çevrimdışı oyun kolu tanılama aracıdır. Uygulama erişilebilirlik hizmeti, sistem geneli tuş eşleme veya başka uygulamalara giriş gönderme içermez. Hesap, konum, internet izni, reklam, analiz SDK ve satın alma bulunmaz.

Kullanıcı görsel testi açtığında yalnız Android tarafından bu ekrana gönderilen geçerli fiziksel oyun kolu tuşunun adı, Android/scan kodu, kaynak, cihaz tipi ve analog eksenleri geçici olarak bellekte görüntülenir. Son 16 giriş yalnız mevcut ekranın belleğinde gösterilir; ekran kapandığında geçmiş temizlenir, kalıcı kaydedilmez. Cihaz seçimi yalnız uygulama süreci belleğindedir. TV kumandası ve bilinmeyen/sanal input tanılama için kaydedilmez. Sistemce ayrılan OEM kısayolları engellenmez.

USB ham tanılama, yalnız VID 2064/PID 571 hedefindeki seçilen saf gamepad/joystick HID arayüzü için Android’in özel kullanıcı izni sonrasında çalışır. Klavye, medya ve sistem arayüzleri kapsam dışıdır. Ham rapor verileri yalnız aktif ön plan testinde bellekte görülür, kalıcı depolanmaz ve paylaşılmaz. Kullanıcı onaylı geçici özel test en fazla 20 saniye sürer ve durdurma, ayrılma, odak kaybı veya arka plana geçince kapatılır. Android USB izin mekanizması atlanmaz.

Uygulama hiçbir veriyi cihaz dışına göndermez, üçüncü kişilerle paylaşmaz veya satmaz. Kalıcı veri veya sunucu hesabı yoktur. Politikaya kullanıcı tıklarsa bağlantı varsayılan tarayıcıda açılır. Sorular: Google Play geliştirici iletişim adresi veya https://github.com/FatihKoc81 .

English summary: Controller Diagnostics is a separate, offline, foreground-only gamepad and USB diagnostic utility. It does not contain an Accessibility Service, global button remapping, network permission, account, advertisement or analytics. Live Android gamepad events and chosen device metadata remain transient in process memory; selected safe USB HID gamepad reports are read only during explicitly permitted bounded foreground tests. No data is collected or transferred off-device.


## T3 Test (ayrı paket)
T3 oturumu yalnız ön planda 30 dakika sürer. Kullanıcı Android tarafından bildirilen giriş cihazını elle seçer; geçici tanılama sırasında bağlantı görünürlüğü, gerçek tuş/eksen ve süresi ölçülür. Ekranı açık tutma isteğe bağlıdır; Bluetooth komutu, fiziksel uyku değişikliği, yapay giriş, kalıcı geçmiş veya arka plan çalışması yoktur. Android Bluetooth ayarlarına yönlendirme dışında Bluetooth izni gerekmez. Bu ayrı Test paketi mevcut Play uygulamasını değiştirmez.


## 1.0.2 giriş düzeltmesi
İsteğe bağlı kısayol filtresi yalnız kullanıcı Android Erişilebilirlik ayarlarından kendi açıp ayrıca seçili fiziksel oyun kolunu ve tek tuşu öğrenerek onay verdiğinde çalışır. Yalnız olayın key/scan/source ve aygıt kimliği geçici bellekte tutulur; okuma, içerik alma, uygulama izleme, ağ, reklam, rastgele tuş üretimi, depolama yoktur. 30 dakika sonra, cihaz ayrılınca veya kullanıcı kapatınca engelleme biter. Android tarafından teslim edilmeyen olay veya analog hareket filtrelenemez. Öğrenilen tuşu engellemek oyuna ulaşmasını da engeller. Kullanıcı isterse yalnız standart global Ana sayfa/Geri işlemini seçebilir. Bu ayrı Test paketi, Play uygulamasını değiştirmez.
