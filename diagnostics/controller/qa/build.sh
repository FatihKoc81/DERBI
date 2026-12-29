#!/bin/bash
set -euo pipefail
cd diagnostics/controller
sdk="$ANDROID_HOME"
bt="$sdk/build-tools/34.0.0"
android="$sdk/platforms/android-36/android.jar"
mkdir -p qa/classes qa/dex
curl --fail --location --silent --show-error https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar -o qa/bundletool.jar
make_bundle(){
 local source="$1" out="$PWD/$2" root="$PWD"
 mkdir -p "$out/classes" "$out/dex"
 # aapt2 serializes source paths in resources.pb: compile relative res/ paths
 # exactly as the original locally signed bundle for each source tree.
 (
 cd "$source"
 javac -source 8 -target 8 -classpath "$android" -d "$out/classes" $(find src -name '*.java')
 "$bt/d8" --lib "$android" --min-api 24 --output "$out/dex" $(find "$out/classes" -name '*.class')
 "$bt/aapt2" compile --dir res -o "$out/resources.zip"
 "$bt/aapt2" link --proto-format -I "$android" --manifest AndroidManifest.xml --min-sdk-version 24 --target-sdk-version 36 -o "$out/resources.apk" "$out/resources.zip"
 )
 python - "$out" <<'PYB'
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
make_bundle . qa/current
make_bundle "$GITHUB_WORKSPACE/prior-controller-checkout/diagnostics/controller" qa/previous
echo "bd970ab2c27972287a522ebb79a7bfea1a9b17c978bf4750a4c5ae2e97f4337a  qa/previous/app.aab" | sha256sum -c
echo "PASS exact v1.0.3 prior unsigned payload"
mkdir -p qa/parser-test
javac -source 8 -target 8 -d qa/parser-test src/com/fatihkoc/controller/UsbGamepadReport.java qa/UsbGamepadReportTest.java
java -cp qa/parser-test com.fatihkoc.controller.UsbGamepadReportTest
sha256sum qa/current/app.aab | tee qa/current/app.aab.sha256
# CI-only signing identity, never the owner's private upload key.
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
for variant in previous current;do
 java -jar qa/bundletool.jar build-apks --bundle=qa/$variant/app.aab --output=qa/$variant/app.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
 unzip -p qa/$variant/app.apks universal.apk > qa/$variant/app.apk
done
javac -source 8 -target 8 -classpath "$android" -d qa/classes qa/UiProbe.java
"$bt/d8" --lib "$android" --min-api 24 --output qa/dex $(find qa/classes -name '*.class')
"$bt/aapt" package -f -M qa/AndroidManifest.xml -I "$android" -F qa/probe-unsigned.apk
(cd qa/dex;"$bt/aapt" add ../probe-unsigned.apk classes.dex)
"$bt/zipalign" -f 4 qa/probe-unsigned.apk qa/probe-aligned.apk
"$bt/apksigner" sign --ks qa/ephemeral.p12 --ks-pass pass:android --ks-key-alias qa --key-pass pass:android --out qa/probe.apk qa/probe-aligned.apk
rm qa/ephemeral.p12
if [[ "$PHYSICAL" == 1 ]];then
  ndk="$(find "$ANDROID_HOME/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
  "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang" -O2 qa/virtual_pad.c -o qa/virtual_pad
fi
