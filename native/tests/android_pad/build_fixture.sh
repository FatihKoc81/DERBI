#!/usr/bin/env bash
# Build same-signed instrumentation only inside disposable native CI. Never upload or distribute it.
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
# Android instrumentation targeting the real release package must match its Test cert.
# Use original CI cache only inside this isolated runner. No private material or
# same-signed fixture is uploaded or exposed. Separate pass files for apksigner.
umask 077
KEY="$HOME/.android/derbi-test/derbi-test.p12"
PASS="$HOME/.android/derbi-test/pass"
test -s "$KEY"; test -s "$PASS"
PDIR="$(mktemp -d)"
trap 'rm -rf "$PDIR"' EXIT
chmod 700 "$PDIR"
cp "$PASS" "$PDIR/ks"; cp "$PASS" "$PDIR/key"
chmod 600 "$PDIR/ks" "$PDIR/key"
"$BT/apksigner" sign --ks "$KEY" --ks-type PKCS12 --ks-key-alias derbitest --ks-pass "file:$PDIR/ks" --key-pass "file:$PDIR/key" --out "$OUT/pad-fixture.apk" "$OUT/aligned.apk"
"$BT/apksigner" verify --print-certs "$OUT/pad-fixture.apk" | grep -F 'certificate SHA-256 digest: c1ef0a809a527457611a17f662ecf95394ae3d56e71e2af6fd68b78ecd7b0ae0'
rm -f "$OUT/aligned.apk" "$OUT/unsigned.apk" "$OUT/pad-fixture.apk.idsig"
chmod 600 "$OUT/pad-fixture.apk"
