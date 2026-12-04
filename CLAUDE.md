# CLAUDE.md

## Proje (2026-12-04)
- Ürün: `native/` Godot 4.3 yerel 3D futbol, yalnız Android telefon (yatay). `android/` eski WebView, geliştirilmez.
- Betikler: `game_state.gd` (autoload, ayarlar/rekor/giriş haritası, kol device -1), `teams.gd` (8 kurgusal kulüp), `footballer.gd` (prosedürel model + saf poz), `ball.gd` (özel fizik), `match.gd` (AI, kurallar, kaleci, tekrar, kamera), `match_hud.gd`, `stadium.gd`, `sfx.gd`, `main_menu.gd`.
- Doğrulama: `godot --headless --fixed-fps 60 --path native --script res://scripts/validate.gd` (tam CPU maçı + kol). CI `godot-android.yml` APK'yı `derbi-android-latest` sürümüne koyar. `VERSION_CODE` = export_presets `version/code`.
- Gerçek kulüp/oyuncu/marka adı kullanılmaz.

## DOĞRUDAN UYGULAMA (sahip kararı 2026-12-02, tüm depolar için kalıcı)

- Testlerden geçen her değişiklik doğrudan varsayılan dala (`main`) birleştirilir ve gönderilir.
- "Birleştireyim mi?", "main'e alayım mı?" gibi onay soruları sorulmaz; PR açılmaz (sahip ayrıca isterse açılır).
- Testler/derleme geçmezse birleştirilmez; hata düzeltilir, tekrar test edilir.
