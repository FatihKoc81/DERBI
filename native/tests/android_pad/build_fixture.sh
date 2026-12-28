#!/usr/bin/env bash
# Build separate disposable emulator-only fixture, never use the game's signing material.
set -euo pipefail
BASE="$(pwd)/native/tests/android_pad"
OUT="$(pwd)/pad-fixture"
mkdir -p "$OUT/classes" "$OUT/dex"
NDK="${ANDROID_NDK_LATEST_HOME:-}"
if [[ ! -d "$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin" ]]; then
  NDK="$(find "$ANDROID_HOME/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
fi
CLANG="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android26-clang"
test -x "$CLANG"
"$CLANG" -O2 "$BASE/virtual_pad.c" -o "$OUT/virtual-pad"
JAR="$ANDROID_HOME/platforms/android-35/android.jar"
BT="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
javac -source 8 -target 8 -cp "$JAR" -d "$OUT/classes" "$BASE/DerbiPadInstrumentation.java"
"$BT/d8" --min-api 24 --lib "$JAR" --output "$OUT/dex" "$(find "$OUT/classes" -name DerbiPadInstrumentation.class)"
"$BT/aapt" package -f -M "$BASE/AndroidManifest.xml" -I "$JAR" -F "$OUT/unsigned.apk"
(cd "$OUT/dex" && zip -q "$OUT/unsigned.apk" classes.dex)
"$BT/zipalign" -f 4 "$OUT/unsigned.apk" "$OUT/aligned.apk"
# New key applies only to this disposable independent fixture app.
umask 077
keytool -genkeypair -noprompt -keystore "$OUT/fixture.p12" -storetype PKCS12 -storepass android -keypass android -alias fixture -dname "CN=Android QA Fixture" -keyalg RSA -validity 1 >/dev/null 2>&1
"$BT/apksigner" sign --ks "$OUT/fixture.p12" --ks-key-alias fixture --ks-pass pass:android --key-pass pass:android --out "$OUT/pad-fixture.apk" "$OUT/aligned.apk"
"$BT/apksigner" verify "$OUT/pad-fixture.apk"
rm -f "$OUT/fixture.p12" "$OUT/aligned.apk" "$OUT/unsigned.apk"
