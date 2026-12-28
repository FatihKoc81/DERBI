#!/usr/bin/env bash
set -euo pipefail
: "${ANDROID_BUILD_TOOLS:?}" "${ANDROID_JAR:?}" "${JAVA_HOME:?}" "${SIGNING_KEYSTORE:?}" "${SIGNING_PASSWORD:?}"
mkdir -p classes dex; rm -f unsigned.apk aligned.apk dex/classes.dex
"$ANDROID_BUILD_TOOLS/aapt" package -f -M AndroidManifest.xml -S res -I "$ANDROID_JAR" -F unsigned.apk
"$JAVA_HOME/bin/javac" -source 8 -target 8 -classpath "$ANDROID_JAR" -d classes $(find src -name '*.java')
"$ANDROID_BUILD_TOOLS/d8" --lib "$ANDROID_JAR" --min-api 21 --output dex $(find classes -name '*.class')
zip -j unsigned.apk dex/classes.dex
"$ANDROID_BUILD_TOOLS/zipalign" -f 4 unsigned.apk aligned.apk
"$ANDROID_BUILD_TOOLS/apksigner" sign --ks "$SIGNING_KEYSTORE" --ks-key-alias fkoltest --ks-pass env:SIGNING_PASSWORD --key-pass env:SIGNING_PASSWORD --out F-KOL-Test-1.0.apk aligned.apk
"$ANDROID_BUILD_TOOLS/apksigner" verify --verbose F-KOL-Test-1.0.apk
