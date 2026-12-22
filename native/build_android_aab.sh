#!/usr/bin/env bash
# DERBİ Google Play paketi (AAB) – 3.29.0. Gradle ile "Android Play" ön ayarı: özellik "play" (oyun içi güncelleyici
# gizli; Play sürümü kendini güncelleyemez), internet ve paket kurma izni yok, hedef API 36 (Play şartı, 31 Ağustos 2026).
# İmza: APK ile aynı anahtar (Play'de "yükleme anahtarı" olarak kullanılır).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT_DIR/native"
OUTPUT_AAB="$ROOT_DIR/DERBI-Play.aab"
GODOT_BIN="${GODOT_BIN:-godot}"
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
KEYSTORE="${DERBI_KEYSTORE:-$HOME/.android/derbi-debug.keystore}"
RUNNER_TEMP="${RUNNER_TEMP:-/tmp}"

command -v "$GODOT_BIN" >/dev/null || { echo "Godot 4 yok" >&2; exit 2; }
command -v java >/dev/null || { echo "Java yok" >&2; exit 2; }
[[ -n "$ANDROID_HOME" && -d "$ANDROID_HOME" ]] || { echo "ANDROID_HOME geçersiz: $ANDROID_HOME" >&2; exit 2; }
[[ -s "$KEYSTORE" ]] || { echo "İmza anahtarı yok: $KEYSTORE" >&2; exit 2; }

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
export/android/debug_keystore = "$KEYSTORE"
export/android/debug_keystore_user = "derbidebug"
export/android/debug_keystore_pass = "derbi-ci-debug"
EOS

export ANDROID_HOME ANDROID_SDK_ROOT="$ANDROID_HOME" JAVA_HOME="$JAVA_HOME_PATH"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="derbidebug"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="derbi-ci-debug"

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
jarsigner -verify "$OUTPUT_AAB" | tail -n 2
jarsigner -verify -verbose -certs "$OUTPUT_AAB" | grep -m1 -E "X.509|CN=" || true
BT="$RUNNER_TEMP/bundletool.jar"
[[ -s "$BT" ]] || curl -fsSL "https://github.com/google/bundletool/releases/download/1.17.2/bundletool-all-1.17.2.jar" -o "$BT"
MANIFEST="$(java -jar "$BT" dump manifest --bundle "$OUTPUT_AAB")"
echo "$MANIFEST" | grep -oE 'package="[^"]+"|android:versionCode="[0-9]+"|android:versionName="[^"]+"|android:targetSdkVersion="[0-9]+"|android:minSdkVersion="[0-9]+"|android:debuggable="[a-z]+"' | sort -u
echo "$MANIFEST" | grep -q 'android:debuggable="true"' && { echo "AAB hata ayıklanabilir!" >&2; exit 3; }
echo "$MANIFEST" | grep -q 'android:targetSdkVersion="36"' || { echo "Hedef API 36 değil" >&2; exit 3; }
echo "$MANIFEST" | grep -q "android:versionCode=\"$GAME_CODE\"" || { echo "Sürüm kodu $GAME_CODE değil" >&2; exit 3; }
echo "$MANIFEST" | grep -q 'REQUEST_INSTALL_PACKAGES' && { echo "Play sürümünde paket kurma izni olmamalı" >&2; exit 3; }
unzip -l "$OUTPUT_AAB" | grep -E "lib/arm64-v8a/.*\.so" | head -n 3
echo "AAB_PATH=$OUTPUT_AAB"
