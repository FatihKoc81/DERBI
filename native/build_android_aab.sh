#!/usr/bin/env bash
# DERBİ Google Play paketi (AAB) – 3.29.0. Gradle ile "Android Play" ön ayarı: özellik "play" (oyun içi güncelleyici
# gizli; Play sürümü kendini güncelleyemez), internet ve paket kurma izni yok, hedef API 36 (Play şartı, 31 Ağustos 2026).
# İmza: yalnız Play yükleme anahtarı (DERBI_UPLOAD_KEYSTORE_B64 + DERBI_UPLOAD_KEY_PASSWORD gizli anahtarları,
# mevcut Play yükleme anahtarı). APK/debug anahtarı kullanılmaz ve burada yeni anahtar üretilmez.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT_DIR/native"
OUTPUT_AAB="$ROOT_DIR/DERBI-Play.aab"
GODOT_BIN="${GODOT_BIN:-godot}"
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
RUNNER_TEMP="${RUNNER_TEMP:-/tmp}"
EXPECTED_UPLOAD_SHA256="1D:68:1D:D3:80:B1:CE:0E:BD:33:7A:57:39:96:45:FE:F3:93:71:64:4C:53:33:7E:91:5C:E6:1D:D1:E3:A8:77"
export LC_ALL=C

command -v "$GODOT_BIN" >/dev/null || { echo "Godot 4 yok" >&2; exit 2; }
command -v java >/dev/null || { echo "Java yok" >&2; exit 2; }
[[ -n "$ANDROID_HOME" && -d "$ANDROID_HOME" ]] || { echo "ANDROID_HOME geçersiz: $ANDROID_HOME" >&2; exit 2; }
if [[ -z "${DERBI_UPLOAD_KEYSTORE_B64:-}" || -z "${DERBI_UPLOAD_KEY_PASSWORD:-}" ]]; then
  echo "::error::Play yükleme anahtarı yok (DERBI_UPLOAD_KEYSTORE_B64 / DERBI_UPLOAD_KEY_PASSWORD). Mevcut kayıtlı Play anahtarını kullanın. AAB üretilmedi." >&2
  exit 2
fi
umask 077
KEYDIR="$(mktemp -d)"
PUBLISHED=0
trap 'rm -rf "$KEYDIR"; if [[ "$PUBLISHED" != 1 ]]; then rm -f "$OUTPUT_AAB"; fi' EXIT
rm -f "$OUTPUT_AAB"
KEYSTORE="$KEYDIR/upload.p12"
printf '%s' "$DERBI_UPLOAD_KEYSTORE_B64" | base64 -d > "$KEYSTORE"
[[ -s "$KEYSTORE" ]] || { echo "Yükleme anahtarı çözülemedi" >&2; exit 2; }
# Select the sole private-key entry whose public certificate matches Play Console.
# Keep the secret out of the keytool process arguments and all output.
export DERBI_UPLOAD_KEY_PASSWORD
KEY_INFO="$(keytool -J-Duser.language=en -J-Duser.country=US -list -v -storetype PKCS12 \
  -keystore "$KEYSTORE" -storepass:env DERBI_UPLOAD_KEY_PASSWORD 2>/dev/null)" ||
  { echo "Kayıtlı Play anahtarı açılamadı" >&2; exit 2; }
mapfile -t MATCHES < <(awk -v expected="$EXPECTED_UPLOAD_SHA256" '
  /^Alias name: / { alias=substr($0,13); private_key=0; leaf=0 }
  /^Entry type: PrivateKeyEntry$/ { private_key=1 }
  /^Certificate\[1\]:$/ { leaf=1 }
  /^Certificate\[[0-9]+\]:$/ && !/^Certificate\[1\]:$/ { leaf=0 }
  private_key && leaf && $1=="SHA256:" && $2==expected { print alias; leaf=0 }
' <<<"$KEY_INFO")
unset KEY_INFO DERBI_UPLOAD_KEYSTORE_B64
[[ ${#MATCHES[@]} == 1 && -n "${MATCHES[0]}" ]] ||
  { echo "PKCS12 içinde Play Console ile eşleşen tek bir özel anahtar bulunamadı" >&2; exit 2; }
KEY_ALIAS="${MATCHES[0]}"

CODES="$(grep '^version/code=' "$PROJECT/export_presets.cfg" | cut -d= -f2 | sort -u)"
GAME_CODE="$(grep '^const VERSION_CODE := ' "$PROJECT/scripts/game_state.gd" | awk '{print $4}')"
[[ "$CODES" == "$GAME_CODE" ]] || { echo "Sürüm uyuşmuyor: ön ayarlar $CODES, oyun $GAME_CODE" >&2; exit 2; }

VERSION_DIR="$("$GODOT_BIN" --version | sed 's/\.official.*//')"
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/$VERSION_DIR"
mkdir -p "$TEMPLATE_DIR"
if [[ ! -s "$TEMPLATE_DIR/android_source.zip" ]]; then
  TPZ="$RUNNER_TEMP/godot-templates.tpz"
  curl -fsSL "https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_export_templates.tpz" -o "$TPZ"
  unzip -oq "$TPZ" "templates/android_*" -d "$RUNNER_TEMP/godot-templates"
  cp "$RUNNER_TEMP/godot-templates/templates/"android_* "$TEMPLATE_DIR/"
  echo "$VERSION_DIR" > "$TEMPLATE_DIR/version.txt"
fi

CONFIG_DIR="$HOME/.config/godot"
mkdir -p "$CONFIG_DIR"
JAVA_HOME_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
cat > "$CONFIG_DIR/editor_settings-4.tres" <<EOS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME_PATH"
EOS

export ANDROID_HOME ANDROID_SDK_ROOT="$ANDROID_HOME" JAVA_HOME="$JAVA_HOME_PATH"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$DERBI_UPLOAD_KEY_PASSWORD"

# Android derleme şablonu (editördeki "Proje > Android derleme şablonunu kur" ile aynı)
rm -rf "$PROJECT/android/build"
mkdir -p "$PROJECT/android/build"
unzip -oq "$TEMPLATE_DIR/android_source.zip" -d "$PROJECT/android/build"
echo "$VERSION_DIR" > "$PROJECT/android/.build_version"
touch "$PROJECT/android/build/.gdignore"
# Play hedef API 36: derleme SDK'sı da 36
sed -i -E 's/(compileSdk[[:space:]]*:[[:space:]]*)[0-9]+/\136/' "$PROJECT/android/build/config.gradle"
grep -nE "compileSdk|targetSdk|minSdk|buildTools" "$PROJECT/android/build/config.gradle" || true
echo "android.suppressUnsupportedCompileSdk=36" >> "$PROJECT/android/build/gradle.properties"

"$GODOT_BIN" --headless --editor --path "$PROJECT" --import
"$GODOT_BIN" --headless --path "$PROJECT" --export-release "Android Play" "$OUTPUT_AAB"
test -s "$OUTPUT_AAB"
ls -l "$OUTPUT_AAB"

# Denetim: imza, hata ayıklanamaz, hedef API, sürüm kodu, 64 bit kitaplık
SIGNATURE_CHECK="$(jarsigner -J-Duser.language=en -J-Duser.country=US -verify "$OUTPUT_AAB" 2>&1)" ||
  { echo "AAB imzası doğrulanamadı" >&2; exit 3; }
if ! grep -Fxq "jar verified." <<<"$SIGNATURE_CHECK" || grep -Fiq "unsigned entries" <<<"$SIGNATURE_CHECK"; then
  echo "AAB imzası eksik veya doğrulanamadı" >&2
  exit 3
fi
AAB_CERTS="$(keytool -J-Duser.language=en -J-Duser.country=US -printcert -jarfile "$OUTPUT_AAB" 2>/dev/null)" ||
  { echo "AAB sertifikası okunamadı" >&2; exit 3; }
mapfile -t AAB_SHA256 < <(awk '/^Signer #[0-9]+:$/ { leaf=0 } /^Certificate #1:$/ { leaf=1 } leaf && $1=="SHA256:" { print $2; leaf=0 }' <<<"$AAB_CERTS")
[[ ${#AAB_SHA256[@]} == 1 && "${AAB_SHA256[0]}" == "$EXPECTED_UPLOAD_SHA256" ]] ||
  { echo "AAB imzası Play Console yükleme sertifikasıyla eşleşmiyor" >&2; exit 3; }
echo "Doğrulanan Play yükleme sertifikası: $EXPECTED_UPLOAD_SHA256"
BT="$RUNNER_TEMP/bundletool.jar"
[[ -s "$BT" ]] || curl -fsSL "https://github.com/google/bundletool/releases/download/1.17.2/bundletool-all-1.17.2.jar" -o "$BT"
MANIFEST="$(java -jar "$BT" dump manifest --bundle "$OUTPUT_AAB")"
echo "$MANIFEST" | grep -oE 'package="[^"]+"|android:versionCode="[0-9]+"|android:versionName="[^"]+"|android:targetSdkVersion="[0-9]+"|android:minSdkVersion="[0-9]+"|android:debuggable="[a-z]+"' | sort -u
echo "$MANIFEST" | grep -q 'android:debuggable="true"' && { echo "AAB hata ayıklanabilir!" >&2; exit 3; }
echo "$MANIFEST" | grep -q 'android:targetSdkVersion="36"' || { echo "Hedef API 36 değil" >&2; exit 3; }
echo "$MANIFEST" | grep -q "android:versionCode=\"$GAME_CODE\"" || { echo "Sürüm kodu $GAME_CODE değil" >&2; exit 3; }
echo "$MANIFEST" | grep -q 'REQUEST_INSTALL_PACKAGES' && { echo "Play sürümünde paket kurma izni olmamalı" >&2; exit 3; }
unzip -l "$OUTPUT_AAB" | grep -E "lib/arm64-v8a/.*\.so" | head -n 3
PUBLISHED=1
echo "AAB_PATH=$OUTPUT_AAB"
