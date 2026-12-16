# DERBİ — Değişiklik Günlüğü

## 2.19.0 — Kayıt güvenliği ve dayanıklılık

- Ayarlar (`derbi.cfg`) ve kariyer (`derbi_kariyer.cfg`) kayıtları artık önce geçici dosyaya yazılır.
- Yeni kayıt başarıyla tamamlanmadan mevcut kayıt ana dosyanın üzerine yazılmaz.
- Her başarılı güncellemede önceki sağlam kayıt `.bak` olarak saklanır.
- Ana kayıt okunamazsa yedek otomatik yüklenir ve ana dosya geri oluşturulur.
- Kayıt hataları sessizce yutulmak yerine Godot uyarı günlüğüne yazılır.
- Android sürüm kodu 32, sürüm adı 2.19.0 olarak güncellendi.

### Test notu
Bu ortamda Godot 4.3 çalıştırılabilir dosyası bulunmadığından motor içi sahne/maç doğrulaması çalıştırılamadı. Android APK derlemesi yapılmış gibi sunulmamıştır.
