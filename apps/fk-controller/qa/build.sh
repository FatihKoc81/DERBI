#!/bin/bash
# FK Controller (com.fatihkoc.fkcontroller) 1.0.0: Controller 1.0.6 kopyası, yeni paket.
# qa/current = Play paketi, qa/test = yan yana kurulan test paketi (com.fatihkoc.fkcontroller.test).
set -euo pipefail
cd apps/fk-controller
sdk="$ANDROID_HOME"
bt="$sdk/build-tools/34.0.0"
android="$sdk/platforms/android-36/android.jar"
mkdir -p qa/classes qa/dex
[ -f qa/bundletool.jar ] || curl --fail --location --silent --show-error https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar -o qa/bundletool.jar
sed -e 's/android:label="FK Controller"/android:label="FK Controller Test"/' -e 's/android:label="FK Controller tuş eşleme"/android:label="FK Controller Test tuş eşleme"/' AndroidManifest.xml > qa/test-manifest.xml
grep -qF 'android:label="FK Controller Test"' qa/test-manifest.xml
make_bundle(){
 local out="$PWD/$1" manifest="$PWD/$2"; shift 2
 rm -rf "$out"; mkdir -p "$out/classes" "$out/dex"
 javac -source 8 -target 8 -classpath "$android" -d "$out/classes" $(find src -name '*.java')
 "$bt/d8" --lib "$android" --min-api 24 --output "$out/dex" $(find "$out/classes" -name '*.class')
 "$bt/aapt2" compile --dir res -o "$out/resources.zip"
 "$bt/aapt2" link --proto-format -I "$android" --manifest "$manifest" --min-sdk-version 24 --target-sdk-version 36 "$@" -o "$out/resources.apk" "$out/resources.zip"
 python3 - "$out" <<'PYB'
import sys
from pathlib import Path
from zipfile import ZipFile
p=Path(sys.argv[1])
with ZipFile(p/'resources.apk') as z,ZipFile(p/'base.zip','w') as out:
 for i in z.infolist():
  n=i.filename
  if n=='AndroidManifest.xml':out.writestr('manifest/AndroidManifest.xml',z.read(n))
  elif n=='resources.pb' or n.startswith('res/'):out.writestr(n,z.read(n))
 out.write(p/'dex/classes.dex','dex/classes.dex')
PYB
 java -jar qa/bundletool.jar build-bundle --modules="$out/base.zip" --output="$out/app.aab"
 java -jar qa/bundletool.jar validate --bundle="$out/app.aab"
}
make_bundle qa/current AndroidManifest.xml
make_bundle qa/test qa/test-manifest.xml --rename-manifest-package com.fatihkoc.fkcontroller.test
mkdir -p qa/parser-test
javac -source 8 -target 8 -d qa/parser-test src/com/fatihkoc/fkcontroller/UsbGamepadReport.java qa/UsbGamepadReportTest.java
java -cp qa/parser-test com.fatihkoc.fkcontroller.UsbGamepadReportTest
sha256sum qa/current/app.aab | tee qa/current/app.aab.sha256
# QA yalnız: tek kullanımlık CI anahtarı. Gerçek yükleme anahtarı burada kullanılmaz.
if [[ "${FKC_SKIP_QA_APKS:-0}" == 1 ]]; then exit 0; fi
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
for variant in current test;do
 java -jar qa/bundletool.jar build-apks --overwrite --bundle=qa/$variant/app.aab --output=qa/$variant/app.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
 unzip -o -p qa/$variant/app.apks universal.apk > qa/$variant/app.apk
done
"$bt/aapt" dump badging qa/current/app.apk | grep -F "package: name='com.fatihkoc.fkcontroller' versionCode='1' versionName='1.0.0'"
"$bt/aapt" dump badging qa/test/app.apk | grep -F "package: name='com.fatihkoc.fkcontroller.test' versionCode='1' versionName='1.0.0'"
javac -source 8 -target 8 -classpath "$android" -d qa/classes qa/UiProbe.java
"$bt/d8" --lib "$android" --min-api 24 --output qa/dex $(find qa/classes -name '*.class')
"$bt/aapt" package -f -M qa/AndroidManifest.xml -I "$android" -F qa/probe-unsigned.apk
(cd qa/dex;"$bt/aapt" add ../probe-unsigned.apk classes.dex)
"$bt/zipalign" -f 4 qa/probe-unsigned.apk qa/probe-aligned.apk
"$bt/apksigner" sign --ks qa/ephemeral.p12 --ks-pass pass:android --ks-key-alias qa --key-pass pass:android --out qa/probe.apk qa/probe-aligned.apk
rm qa/ephemeral.p12
if [[ "${PHYSICAL:-0}" == 1 ]];then
  ndk="$(find "$ANDROID_HOME/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
  "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang" -O2 qa/virtual_pad.c -o qa/virtual_pad
fi
