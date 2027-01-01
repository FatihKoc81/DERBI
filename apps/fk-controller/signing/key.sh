#!/bin/bash
# FK Controller yükleme anahtarı: bir kez üretilir, sonra hep aynısı kullanılır. ASLA yeniden üretilmez.
# Anahtar + parolası tek bir tar içinde AES-256 (PBKDF2 600000) ile şifreli olarak depoda durur.
# Şifre çözme anahtarı (KEK) yalnız GitHub secret'ından türetilir; hiçbir parola günlüğe yazılmaz.
# Çıktı: $OUT/upload.p12 ve $OUT/pass.txt (yalnız bu sanal makinede, iş bitince silinir).
set -euo pipefail
S=apps/fk-controller/signing
ENC=$S/fk-controller-upload.tar.enc
CERT=$S/fk-controller-upload-cert.pem
OUT="$1"; umask 077; mkdir -p "$OUT"
[ -n "${KEK_SOURCE:-}" ] || { echo "::error::Anahtar sırrı yok (DERBI_UPLOAD_KEY_PASSWORD)."; exit 1; }
KEK="$(python3 -c 'import hmac,hashlib,os;print(hmac.new(os.environ["KEK_SOURCE"].encode(),b"FK-Controller-upload-KEK-v1",hashlib.sha256).hexdigest())')"
echo "::add-mask::$KEK"; export KEK
if [ -f "$ENC" ]; then
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -md sha256 -pass env:KEK -in "$ENC" -out "$OUT/k.tar"
  tar -xf "$OUT/k.tar" -C "$OUT"; rm -f "$OUT/k.tar"
  echo "::add-mask::$(cat "$OUT/pass.txt")"
  echo "NEW_KEY=0" >> "${GITHUB_ENV:-/dev/null}"
  echo "Kayıtlı FK Controller yükleme anahtarı açıldı."
else
  if [ -f "$CERT" ]; then echo "::error::Sertifika var ama şifreli anahtar yok. Yeni anahtar ÜRETİLMEDİ."; exit 1; fi
  PASS="$(openssl rand -base64 36 | tr -d '/+=\n' | cut -c1-32)"; echo "::add-mask::$PASS"
  printf '%s' "$PASS" > "$OUT/pass.txt"; export KSPASS="$PASS"
  keytool -genkeypair -noprompt -storetype PKCS12 -keystore "$OUT/upload.p12" -storepass:env KSPASS -keypass:env KSPASS \
    -alias fkcontrollerupload -dname "CN=FK Controller Upload, O=FK GAME, C=TR" -keyalg RSA -keysize 4096 -validity 10000 >/dev/null 2>&1
  (cd "$OUT" && tar -cf k.tar upload.p12 pass.txt)
  openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -md sha256 -salt -pass env:KEK -in "$OUT/k.tar" -out "$ENC"
  # Geri açılabildiğini hemen doğrula
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -md sha256 -pass env:KEK -in "$ENC" | cmp - "$OUT/k.tar"
  rm -f "$OUT/k.tar"
  keytool -exportcert -rfc -keystore "$OUT/upload.p12" -storepass:env KSPASS -alias fkcontrollerupload > "$CERT"
  unset PASS KSPASS
  echo "NEW_KEY=1" >> "${GITHUB_ENV:-/dev/null}"
  echo "Yeni FK Controller yükleme anahtarı üretildi ve şifreli yedeği yazıldı."
fi
keytool -printcert -file "$CERT" | grep -E "SHA1:|SHA256:|Owner:" | sed 's/^[[:space:]]*//'
